/**
 * Test di integrazione del callable `placeBet` sugli emulator Firebase.
 * Coprono: validazione input, guard sport (esiste + solo 1v1, case-
 * insensitive), quote ricalcolate server-side, addebito atomico delle lire,
 * schema del doc scommessa, saldo insufficiente, concorrenza.
 */
import { beforeEach, describe, expect, it } from 'vitest'
import {
  adminDb,
  callFunction,
  createTestUser,
  getDoc,
  resetFirestore,
  seedBanco,
  seedHistoryMatches,
  seedSport,
  type TestUser,
} from './helpers'

interface PlaceBetResult {
  betId: string
  odds: { team1: number; team2: number }
  potentialWin: number
  lireBalance: number
}

interface BetDoc {
  playerId: string
  creator: string
  sport: string
  sportTitle: string
  team1: string[]
  team2: string[]
  predictedWinner: string
  betAmount: number
  odds: number
  betType: string
  potentialWin: number
  status: string
  date: string
  team1DisplayName: string
  team2DisplayName: string
}

beforeEach(resetFirestore)

/** Setup tipico: sport 1v1 + config banco + due giocatori con storico H2H. */
async function setupBetting(opts: { historyCount?: number } = {}) {
  await seedSport('Calcio')
  await seedBanco()
  const p1 = await createTestUser({ sportElo: { calcio: 600 } })
  const p2 = await createTestUser({ sportElo: { calcio: 500 } })
  if ((opts.historyCount ?? 0) > 0) {
    await seedHistoryMatches(p1.uid, p2.uid, 'calcio', opts.historyCount)
  }
  return { p1, p2 }
}

function placeBet(data: unknown, user?: TestUser) {
  return callFunction<PlaceBetResult>('placeBet', data, user?.idToken)
}

describe('placeBet — happy path', () => {
  it('scommessa 1v1 valida: addebito atomico e doc bet conforme allo schema', async () => {
    const { p1, p2 } = await setupBetting({ historyCount: 5 })

    const res = await placeBet(
      { sport: 'calcio', team1: [p1.uid], team2: [p2.uid], predictedWinner: 'Team1', betAmount: 100 },
      p1,
    )
    expect(res.ok, res.message).toBe(true)
    const { betId, odds, potentialWin, lireBalance } = res.result!

    expect(lireBalance).toBe(p1.lire - 100)
    expect(odds.team1).toBeGreaterThan(0)
    expect(potentialWin).toBe(Math.floor(100 * odds.team1))

    const bet = await getDoc<BetDoc>(`bets/${betId}`)
    expect(bet).not.toBeNull()
    expect(bet!.playerId).toBe(p1.uid)
    expect(bet!.creator).toBe(p1.uid)
    expect(bet!.sport).toBe('calcio')
    expect(bet!.sportTitle).toBe('CALCIO')
    expect(bet!.team1).toEqual([p1.uid])
    expect(bet!.team2).toEqual([p2.uid])
    expect(bet!.predictedWinner).toBe('Team1')
    expect(bet!.betAmount).toBe(100)
    expect(bet!.odds).toBe(odds.team1)
    expect(bet!.potentialWin).toBe(potentialWin)
    expect(bet!.status).toBe('pending')
    expect(bet!.betType).toBe('winner')
    // date è una stringa ISO-8601 (non un Timestamp)
    expect(typeof bet!.date).toBe('string')
    expect(Number.isNaN(Date.parse(bet!.date))).toBe(false)
    expect(bet!.team1DisplayName).toBe(`${p1.nome} ${p1.cognome}`)

    const player = await getDoc<{ lire: number }>(`players/${p1.uid}`)
    expect(player!.lire).toBe(p1.lire - 100)
  })

  it('D1: squadre multi-giocatore (2v2) vengono rifiutate — scommesse solo 1v1', async () => {
    await seedSport('Briscola')
    await seedBanco()
    const a = await createTestUser()
    const b = await createTestUser()
    const c = await createTestUser()
    const d = await createTestUser()

    const res = await placeBet(
      {
        sport: 'briscola',
        team1: [a.uid, b.uid],
        team2: [c.uid, d.uid],
        predictedWinner: 'Team2',
        betAmount: 250,
      },
      a,
    )
    expect(res.ok).toBe(false)
    expect(res.status).toBe('invalid-argument')
    expect(res.message).toMatch(/un solo giocatore/i)
    const bets = await adminDb.collection('bets').get()
    expect(bets.empty).toBe(true)
  })

  it('D1: uid duplicati in una squadra → rifiuto con label del lato corretto', async () => {
    await seedSport('Briscola')
    await seedBanco()
    const a = await createTestUser()
    const b = await createTestUser()

    const res = await placeBet(
      { sport: 'briscola', team1: [a.uid], team2: [b.uid, b.uid], predictedWinner: 'Team2', betAmount: 10 },
      a,
    )
    expect(res.ok).toBe(false)
    expect(res.status).toBe('invalid-argument')
    expect(res.message).toMatch(/Squadra 2/)
    expect(res.message).toMatch(/un solo giocatore/i)
  })

  it('lo sport è-case-insensitive: "Calcio" e "  BRISCOLA  " matchano i doc sports', async () => {
    await seedSport('Briscola') // nome con capitalizzazione originale
    await seedBanco()
    const p1 = await createTestUser()
    const p2 = await createTestUser()
    await seedHistoryMatches(p1.uid, p2.uid, 'briscola', 5)

    const res = await placeBet(
      { sport: '  BRISCOLA ', team1: [p1.uid], team2: [p2.uid], predictedWinner: 'Team2', betAmount: 10 },
      p1,
    )
    expect(res.ok, res.message).toBe(true)
    expect((await getDoc<BetDoc>(`bets/${res.result!.betId}`))!.sport).toBe('briscola')
  })
})

describe('placeBet — guard sport', () => {
  it('rifiuta uno sport free-for-all (non liquidabile)', async () => {
    await seedSport('Trivia', 'freeForAll')
    await seedBanco()
    const p1 = await createTestUser()
    const p2 = await createTestUser()

    const res = await placeBet(
      { sport: 'trivia', team1: [p1.uid], team2: [p2.uid], predictedWinner: 'Team1', betAmount: 10 },
      p1,
    )
    expect(res.ok).toBe(false)
    expect(res.status).toBe('invalid-argument')
    expect(res.message).toMatch(/1 contro 1/i)
    // nessuna scommessa scritta, saldo intatto
    const bets = await adminDb.collection('bets').get()
    expect(bets.empty).toBe(true)
  })

  it('rifiuta uno sport inesistente', async () => {
    await seedBanco()
    const p1 = await createTestUser()
    const p2 = await createTestUser()

    const res = await placeBet(
      { sport: 'pallavolio', team1: [p1.uid], team2: [p2.uid], predictedWinner: 'Team1', betAmount: 10 },
      p1,
    )
    expect(res.ok).toBe(false)
    expect(res.status).toBe('invalid-argument')
    expect(res.message).toMatch(/Sport non trovato/)
  })
})

describe('placeBet — validazione input', () => {
  it('richiede autenticazione', async () => {
    const res = await placeBet({ sport: 'calcio', team1: ['a'], team2: ['b'], predictedWinner: 'Team1', betAmount: 10 })
    expect(res.ok).toBe(false)
    // Lo status è normalizzato in kebab-case come nel client SDK reale
    expect(res.status).toBe('unauthenticated')
  })

  it('rifiuta team vuoti, non-array, uid non validi o sovrapposti (D1: 1 uid per squadra)', async () => {
    await seedSport('Calcio')
    await seedBanco()
    const p1 = await createTestUser()
    const p2 = await createTestUser()
    const base = { sport: 'calcio', predictedWinner: 'Team1' as const, betAmount: 10 }

    const cases: [unknown, unknown, RegExp][] = [
      [[], [p2.uid], /Squadra 1/], // squadra vuota
      [[p1.uid], [], /Squadra 2/], // squadra vuota
      [p1.uid, [p2.uid], /Squadra 1/], // team non è un array
      [[''], [p2.uid], /uid non valido/], // uid stringa vuota
      [[123], [p2.uid], /uid non valido/], // uid non stringa
      [[p1.uid], [p1.uid], /entrambe le squadre/], // stesso giocatore in entrambe
      [[p1.uid, p2.uid], [p2.uid], /un solo giocatore/], // più di 1 uid (D1)
    ]
    for (const [team1, team2, msg] of cases) {
      const res = await placeBet({ ...base, team1, team2 }, p1)
      expect(res.ok, JSON.stringify({ team1, team2, message: res.message })).toBe(false)
      expect(res.status).toBe('invalid-argument')
      expect(res.message).toMatch(msg)
    }
  })

  it('rifiuta predictedWinner mancante o non valido', async () => {
    await seedSport('Calcio')
    await seedBanco()
    const p1 = await createTestUser()
    const p2 = await createTestUser()
    for (const pw of [undefined, 'Team3', 'team1', null]) {
      const res = await placeBet(
        { sport: 'calcio', team1: [p1.uid], team2: [p2.uid], predictedWinner: pw, betAmount: 10 },
        p1,
      )
      expect(res.ok).toBe(false)
      expect(res.status).toBe('invalid-argument')
    }
  })

  it('rifiuta importi non interi, zero, negativi o oltre il massimo', async () => {
    await seedSport('Calcio')
    await seedBanco()
    const p1 = await createTestUser()
    const p2 = await createTestUser()
    for (const amount of [0, -5, 1.5, 1_000_001, '100', null]) {
      const res = await placeBet(
        { sport: 'calcio', team1: [p1.uid], team2: [p2.uid], predictedWinner: 'Team1', betAmount: amount },
        p1,
      )
      expect(res.ok, `amount=${String(amount)}`).toBe(false)
      expect(res.status).toBe('invalid-argument')
    }
  })
})

describe('placeBet — quote e saldo', () => {
  it('1v1 senza storico scontri diretti: quote non disponibili', async () => {
    const { p1, p2 } = await setupBetting({ historyCount: 0 }) // < 5 H2H

    const res = await placeBet(
      { sport: 'calcio', team1: [p1.uid], team2: [p2.uid], predictedWinner: 'Team1', betAmount: 10 },
      p1,
    )
    expect(res.ok).toBe(false)
    expect(res.status).toBe('invalid-argument')
    expect(res.message).toMatch(/scontri diretti/i)
  })

  it('saldo insufficiente: failed-precondition, saldo e bets intatti', async () => {
    const { p1, p2 } = await setupBetting({ historyCount: 5 })
    // p1 ha 1000 lire: ne prova 5000
    await adminDb.doc(`players/${p1.uid}`).update({ lire: 50 })

    const res = await placeBet(
      { sport: 'calcio', team1: [p1.uid], team2: [p2.uid], predictedWinner: 'Team1', betAmount: 100 },
      p1,
    )
    expect(res.ok).toBe(false)
    expect(res.status).toBe('failed-precondition')
    expect(res.message).toMatch(/Saldo insufficiente/)
    const bets = await adminDb.collection('bets').get()
    expect(bets.empty).toBe(true)
    const player = await getDoc<{ lire: number }>(`players/${p1.uid}`)
    expect(player!.lire).toBe(50)
  })

  it('atomicità: due scommesse concorrenti oltre il saldo → ne passa una sola', async () => {
    const { p1, p2 } = await setupBetting({ historyCount: 5 })
    await adminDb.doc(`players/${p1.uid}`).update({ lire: 150 })

    const bet = { sport: 'calcio', team1: [p1.uid], team2: [p2.uid], predictedWinner: 'Team1' as const, betAmount: 100 }
    const [r1, r2] = await Promise.all([placeBet(bet, p1), placeBet(bet, p1)])

    const okCount = [r1, r2].filter((r) => r.ok).length
    expect(okCount).toBe(1)
    const bets = await adminDb.collection('bets').where('playerId', '==', p1.uid).get()
    expect(bets.size).toBe(1)
    const player = await getDoc<{ lire: number }>(`players/${p1.uid}`)
    expect(player!.lire).toBe(50)
  })
})
