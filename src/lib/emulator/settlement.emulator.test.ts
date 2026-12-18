/**
 * Test di integrazione della liquidazione scommesse sugli emulator:
 * la Netlify Function `settle-bets` (invocata in-process dai test, come
 * fa il client dopo aver registrato una partita) liquidata le scommesse
 * pendenti su partite già decise — dritto/invertito/pareggio/squadre
 * diverse — più payout e statistiche del banco, idempotenza e backfill.
 *
 * Le scommesse vengono seminate direttamente (come quelle ereditate dalla
 * vecchia app), poi si crea la partita e si invoca la liquidazione:
 * niente più trigger asincroni, quindi nessun polling né sleep.
 */
import { beforeEach, describe, expect, it } from 'vitest'
import {
  adminDb,
  callFunction,
  createTestUser,
  getDoc,
  resetFirestore,
  seedBanco,
  seedMatch,
  type TestUser,
} from './helpers'

interface BetDoc {
  playerId: string
  status: string
  betAmount: number
  odds: number
  potentialWin: number
  settledAt?: unknown
}

interface BancoDoc {
  Guadagno?: number
  TotalScommesseRisolte?: number
  ImportoTotaleScommesso?: number
  MediaGuadagno?: number
  ScommesseVinte?: number
  ScommessePerse?: number
}

interface SettleResult {
  settled: number
  skipped: number
}

const SPORT = 'briscola'

beforeEach(resetFirestore)

/** Scommessa pending seminata a mano (shape identica a quella di placeBet). */
async function seedPendingBet(
  bettor: TestUser,
  fields: {
    team1: string[]
    team2: string[]
    predictedWinner: 'Team1' | 'Team2'
    betAmount?: number
    odds?: number
  },
): Promise<string> {
  const betAmount = fields.betAmount ?? 100
  const odds = fields.odds ?? 2
  const ref = await adminDb.collection('bets').add({
    playerId: bettor.uid,
    creator: bettor.uid,
    sport: SPORT,
    sportTitle: SPORT.toUpperCase(),
    team1: fields.team1,
    team2: fields.team2,
    predictedWinner: fields.predictedWinner,
    betAmount,
    odds,
    betType: 'winner',
    potentialWin: Math.floor(betAmount * odds),
    status: 'pending',
    date: new Date().toISOString(),
    team1DisplayName: 'Squadra 1',
    team2DisplayName: 'Squadra 2',
  })
  return ref.id
}

async function betStatus(betId: string): Promise<string | undefined> {
  return (await getDoc<BetDoc>(`bets/${betId}`))?.status
}

/** Invoca `settle-bets` autenticato e ne pretende il successo. */
async function settle(bettor: TestUser): Promise<SettleResult> {
  const res = await callFunction<SettleResult>('settleBets', {}, bettor.idToken)
  expect(res.ok, res.message).toBe(true)
  return res.result!
}

describe('settle-bets — liquidazione alla creazione partita', () => {
  it('vittoria dritta: payout accreditato al scommettitore e banco aggiornato', async () => {
    const bettor = await createTestUser()
    const a = await createTestUser()
    const b = await createTestUser()
    const c = await createTestUser()
    const d = await createTestUser()
    const betId = await seedPendingBet(bettor, {
      team1: [a.uid, b.uid],
      team2: [c.uid, d.uid],
      predictedWinner: 'Team1',
    })

    // Partita con team1 nell'ORDINE INVERTITO (uguaglianza come insieme)
    await seedMatch({ sport: SPORT, team1: [b.uid, a.uid], team2: [c.uid, d.uid], winnerId: 'Team1' })

    const res = await settle(bettor)
    expect(res.settled).toBe(1)
    expect(res.skipped).toBe(0)

    const player = await getDoc<{ lire: number }>(`players/${bettor.uid}`)
    expect(player!.lire).toBe(bettor.lire + 200) // floor(100 · 2)
    const bet = await getDoc<BetDoc>(`bets/${betId}`)
    expect(bet!.settledAt).toBeTruthy()

    const banco = await getDoc<BancoDoc>('banco/stats')
    // Prima scommessa del banco: MediaGuadagno parte da sé (old = gainLoss)
    expect(banco!.Guadagno).toBe(-100) // 100 − 200
    expect(banco!.TotalScommesseRisolte).toBe(1)
    expect(banco!.ImportoTotaleScommesso).toBe(100)
    expect(banco!.ScommesseVinte).toBe(1)
    expect(banco!.MediaGuadagno).toBe(-100)
  })

  it('orientamento invertito: bet team2 vince quando la partita ribalta le squadre', async () => {
    const bettor = await createTestUser()
    const a = await createTestUser()
    const b = await createTestUser()
    const betId = await seedPendingBet(bettor, {
      team1: [a.uid],
      team2: [b.uid],
      predictedWinner: 'Team2',
    })

    // Partita speculare: [b] vs [a]. Vince Team1 della partita = [b],
    // cioè il Team2 della bet (predizione 'Team2') → la bet VINCE.
    await seedMatch({ sport: SPORT, team1: [b.uid], team2: [a.uid], winnerId: 'Team1' })

    const res = await settle(bettor)
    expect(res.settled).toBe(1)
    expect(await betStatus(betId)).toBe('won')
    const player = await getDoc<{ lire: number }>(`players/${bettor.uid}`)
    expect(player!.lire).toBe(bettor.lire + 200)
  })

  it('scommessa persa: nessun payout, il banco incassa la scommessa', async () => {
    const bettor = await createTestUser()
    const a = await createTestUser()
    const b = await createTestUser()
    const betId = await seedPendingBet(bettor, {
      team1: [a.uid],
      team2: [b.uid],
      predictedWinner: 'Team1',
    })

    await seedMatch({ sport: SPORT, team1: [a.uid], team2: [b.uid], winnerId: 'Team2' })

    const res = await settle(bettor)
    expect(res.settled).toBe(1)
    expect(await betStatus(betId)).toBe('lost')
    const player = await getDoc<{ lire: number }>(`players/${bettor.uid}`)
    expect(player!.lire).toBe(bettor.lire) // la scommessa era già stata addebitata
    const banco = await getDoc<BancoDoc>('banco/stats')
    expect(banco!.Guadagno).toBe(100)
    expect(banco!.ScommessePerse).toBe(1)
    // increment(0) materializza comunque il campo: vale 0, non undefined
    expect(banco!.ScommesseVinte).toBe(0)
  })

  it('partita in pareggio (winnerId ""): la scommessa resta pending', async () => {
    const bettor = await createTestUser()
    const a = await createTestUser()
    const b = await createTestUser()
    const betId = await seedPendingBet(bettor, {
      team1: [a.uid],
      team2: [b.uid],
      predictedWinner: 'Team1',
    })

    await seedMatch({ sport: SPORT, team1: [a.uid], team2: [b.uid], winnerId: '' })

    // La partita non è decisa: la liquidazione non deve toccare la bet.
    const res = await settle(bettor)
    expect(res.settled).toBe(0)
    expect(res.skipped).toBe(1)
    expect(await betStatus(betId)).toBe('pending')
    const banco = await getDoc<BancoDoc>('banco/stats')
    expect(banco).toBeNull()
  })

  it('squadre diverse dalla scommessa: nessun effetto', async () => {
    const bettor = await createTestUser()
    const a = await createTestUser()
    const b = await createTestUser()
    const estraneo = await createTestUser()
    const betId = await seedPendingBet(bettor, { team1: [a.uid], team2: [b.uid], predictedWinner: 'Team1' })

    await seedMatch({ sport: SPORT, team1: [a.uid], team2: [estraneo.uid], winnerId: 'Team1' })

    const res = await settle(bettor)
    expect(res.settled).toBe(0)
    expect(res.skipped).toBe(1)
    expect(await betStatus(betId)).toBe('pending')
  })
})

describe('backfill settleBets', () => {
  it('senza autenticazione viene rifiutato (unauthenticated)', async () => {
    await seedBanco()
    const bettor = await createTestUser()
    const a = await createTestUser()
    const b = await createTestUser()
    await seedMatch({ sport: SPORT, team1: [a.uid], team2: [b.uid], winnerId: 'Team1' })
    const betId = await seedPendingBet(bettor, { team1: [a.uid], team2: [b.uid], predictedWinner: 'Team1' })

    const res = await callFunction<{ settled: number }>('settleBets', {})
    expect(res.ok).toBe(false)
    expect(res.status).toBe('unauthenticated')
    // Nessuna scommessa liquidata e nessun movimento di lire/banco.
    expect(await betStatus(betId)).toBe('pending')
    const banco = await getDoc<BancoDoc>('banco/stats')
    expect(banco!.TotalScommesseRisolte).toBeUndefined()
  })

  it('liquida le scommesse pendenti su partite già decise, poi è idempotente', async () => {
    const bettor = await createTestUser()
    const a = await createTestUser()
    const b = await createTestUser()
    // Caso backfill: la partita è già stata disputata PRIMA della scommessa
    // (es. scommesse ereditate dalla vecchia app, mai liquidate per il bug
    // del campo `winner`): la liquidazione le recupera lo stesso.
    await seedMatch({ sport: SPORT, team1: [a.uid], team2: [b.uid], winnerId: 'Team1' })
    const betId = await seedPendingBet(bettor, { team1: [a.uid], team2: [b.uid], predictedWinner: 'Team1' })

    const first = await callFunction<SettleResult>('settleBets', {}, bettor.idToken)
    expect(first.ok, first.message).toBe(true)
    expect(first.result!.settled).toBe(1)
    expect(first.result!.skipped).toBe(0)
    expect(await betStatus(betId)).toBe('won')
    const lireDopo = (await getDoc<{ lire: number }>(`players/${bettor.uid}`))!.lire
    expect(lireDopo).toBe(bettor.lire + 200)

    // Seconda passata: nulla da liquidare, né lire né banco si toccano
    const second = await callFunction<SettleResult>('settleBets', {}, bettor.idToken)
    expect(second.ok).toBe(true)
    expect(second.result!.settled).toBe(0)
    expect((await getDoc<{ lire: number }>(`players/${bettor.uid}`))!.lire).toBe(lireDopo)
    const banco = await getDoc<BancoDoc>('banco/stats')
    expect(banco!.TotalScommesseRisolte).toBe(1)
  })

  it('sceglie la partita DECISA più recente tra più corrispondenze', async () => {
    const bettor = await createTestUser()
    const a = await createTestUser()
    const b = await createTestUser()
    // Vecchia: vince Team1. Nuova (più recente): vince Team2.
    await seedMatch({
      sport: SPORT,
      team1: [a.uid],
      team2: [b.uid],
      winnerId: 'Team1',
      date: new Date(Date.now() - 2 * 86_400_000),
    })
    await seedMatch({
      sport: SPORT,
      team1: [a.uid],
      team2: [b.uid],
      winnerId: 'Team2',
      date: new Date(Date.now() - 86_400_000),
    })
    const betId = await seedPendingBet(bettor, { team1: [a.uid], team2: [b.uid], predictedWinner: 'Team1' })

    const res = await callFunction<{ settled: number }>('settleBets', {}, bettor.idToken)
    expect(res.ok, res.message).toBe(true)
    expect(res.result!.settled).toBe(1)
    // La più recente dice Team2 → la predizione Team1 è persa
    expect(await betStatus(betId)).toBe('lost')
  })

  it('scommesse senza partita corrispondente restano pending e vengono saltate', async () => {
    const bettor = await createTestUser()
    const a = await createTestUser()
    const b = await createTestUser()
    const betId = await seedPendingBet(bettor, { team1: [a.uid], team2: [b.uid], predictedWinner: 'Team1' })

    const res = await callFunction<SettleResult>('settleBets', {}, bettor.idToken)
    expect(res.ok).toBe(true)
    expect(res.result!.settled).toBe(0)
    expect(res.result!.skipped).toBe(1)
    expect(await betStatus(betId)).toBe('pending')
  })
})

describe('banco/stats — formula MediaGuadagno mobile', () => {
  it('MediaGuadagno = (vecchia · 3 + variazione) / 4 su scommessa persa', async () => {
    await seedBanco({
      Guadagno: 0,
      TotalScommesseRisolte: 0,
      ImportoTotaleScommesso: 0,
      MediaGuadagno: 250, // come il dato live ereditato
      ScommesseVinte: 0,
      ScommessePerse: 0,
    })
    const bettor = await createTestUser()
    const a = await createTestUser()
    const b = await createTestUser()
    const betId = await seedPendingBet(bettor, { team1: [a.uid], team2: [b.uid], predictedWinner: 'Team2' })

    await seedMatch({ sport: SPORT, team1: [a.uid], team2: [b.uid], winnerId: 'Team1' })
    await settle(bettor)
    expect(await betStatus(betId)).toBe('lost')

    const banco = await getDoc<BancoDoc>('banco/stats')
    expect(banco!.Guadagno).toBe(100)
    expect(banco!.MediaGuadagno).toBe((250 * 3 + 100) / 4) // 212.5
    expect(banco!.TotalScommesseRisolte).toBe(1)
  })
})
