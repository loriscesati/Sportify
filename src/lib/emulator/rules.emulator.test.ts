/**
 * Test di integrazione delle REGOLE Firestore (Fase C roadmap).
 *
 * A differenza degli altri file di emulator (Admin SDK, che bypassa le
 * regole), qui si scrive con il client SDK reale: è l'unico modo per
 * verificare che `firestore.rules` permetta i flussi legittimi (recordMatch,
 * incluso il caso del registratore non partecipante) e rifiuti quelli
 * frodati (ELO senza partita valida, `lire`, `mail`, bets, banco).
 *
 * Richiede VITE_EMULATORS=true: firebase.ts collega il client SDK agli
 * emulator locali (auth 9099, firestore 8080).
 */
import { signInWithEmailAndPassword, signOut } from 'firebase/auth'
import {
  addDoc,
  collection,
  doc,
  getDoc as clientGetDoc,
  updateDoc,
} from 'firebase/firestore'
import { afterEach, beforeEach, describe, expect, it } from 'vitest'
import { auth, db } from '../firebase'
import { recordMatch } from '../matches'
import type { Sport } from '../types'
import {
  createTestUser,
  getDoc,
  resetFirestore,
  TEST_PASSWORD,
  type TestUser,
} from './helpers'

const SPORT: Sport = {
  id: 'tennis-sport',
  name: 'Tennis',
  eloType: 'oneVsOne',
  scoreType: 'simple',
}

/** Attende che una promise venga rifiutata dalle regole (permission-denied). */
async function expectDenied(promise: Promise<unknown>): Promise<void> {
  try {
    await promise
  } catch (err) {
    expect((err as { code?: string }).code).toBe('permission-denied')
    return
  }
  throw new Error('Operazione che le regole dovevano rifiutare: invece è passata')
}

async function signIn(user: TestUser): Promise<void> {
  await signInWithEmailAndPassword(auth, user.email, TEST_PASSWORD)
}

beforeEach(resetFirestore)

afterEach(async () => {
  await signOut(auth).catch(() => {})
})

describe('regole: flussi legittimi', () => {
  it('recordMatch 1v1 completa: partita + ELO giocatori (partita committata prima degli update)', async () => {
    const a = await createTestUser()
    const b = await createTestUser()
    await signIn(a)

    // Flusso client reale: recordMatch committa prima la partita (fase 1) poi
    // aggiorna i giocatori con il puntatore `last_match_id` (fase 2). Le regole
    // valutano `exists(matches/…)` sullo stato committato: qui verifichiamo che
    // il doppio step funzioni e che ELO + partita risultino coerenti.
    const outcome = await recordMatch(
      {
        sport: SPORT,
        playerIds: [a.uid, b.uid],
        result: { kind: 'scores', scores: [2, 0] },
      },
      a.uid,
    )

    expect(outcome.matchId).toBeTruthy()
    expect(outcome.eloChanges[a.uid]).toBeGreaterThan(0)
    expect(outcome.eloChanges[b.uid]).toBeLessThan(0)

    const match = await getDoc(`matches/${outcome.matchId}`)
    expect(match?.creator).toBe(a.uid)
    expect(match?.type).toBe('oneVsOne')

    const playerA = await getDoc<{ last_match_id?: string; general_elo?: number }>(
      `players/${a.uid}`,
    )
    expect(playerA?.last_match_id).toBe(outcome.matchId)
    expect(playerA?.general_elo).not.toBe(500)
  })

  it('recordMatch con registratore NON partecipante (creator ∉ players[])', async () => {
    const a = await createTestUser()
    const b = await createTestUser()
    const referee = await createTestUser()
    await signIn(referee)

    const outcome = await recordMatch(
      {
        sport: SPORT,
        playerIds: [a.uid, b.uid],
        result: { kind: 'scores', scores: [2, 0] },
      },
      referee.uid,
    )

    expect(outcome.matchId).toBeTruthy()
    const match = await getDoc(`matches/${outcome.matchId}`)
    expect(match?.creator).toBe(referee.uid)

    const playerA = await getDoc<{ last_match_id?: string }>(`players/${a.uid}`)
    expect(playerA?.last_match_id).toBe(outcome.matchId)

    // Il registratore non ha giocato: il suo documento resta intatto.
    const refereeDoc = await getDoc<{ last_match_id?: string }>(`players/${referee.uid}`)
    expect(refereeDoc?.last_match_id).toBeUndefined()
  })
})

describe('regole: ELO frodati rifiutati', () => {
  it('update ELO senza puntatore last_match_id rifiutato', async () => {
    const a = await createTestUser()
    await signIn(a)
    await expectDenied(
      updateDoc(doc(db, 'players', a.uid), {
        sport_details: { tennis: { punteggio: 9999 } },
        general_elo: 9999,
        total_games_played: 10,
      }),
    )
  })

  it('update ELO con puntatore a partita inesistente rifiutato', async () => {
    const a = await createTestUser()
    await signIn(a)
    await expectDenied(
      updateDoc(doc(db, 'players', a.uid), {
        last_match_id: 'partita-inesistente',
        general_elo: 9999,
        total_games_played: 10,
        sport_details: {},
      }),
    )
  })

  it('update ELO usando la partita di un altro creator rifiutato', async () => {
    const a = await createTestUser()
    const b = await createTestUser()
    await signIn(a)
    const { matchId } = await recordMatch(
      {
        sport: SPORT,
        playerIds: [a.uid, b.uid],
        result: { kind: 'scores', scores: [2, 0] },
      },
      a.uid,
    )

    // B (partecipante, ma NON creator) prova a ri-applicare l'ELO della
    // partita registrata da A: la regola esige creator == richiedente.
    await signIn(b)
    await expectDenied(
      updateDoc(doc(db, 'players', a.uid), {
        last_match_id: matchId,
        general_elo: 9999,
        total_games_played: 10,
        sport_details: {},
      }),
    )
  })

  it('update ELO di un giocatore fuori dalla partita rifiutato', async () => {
    const a = await createTestUser()
    const b = await createTestUser()
    const c = await createTestUser()
    const d = await createTestUser() // estraneo alla partita
    await signIn(a)
    const { matchId } = await recordMatch(
      {
        sport: SPORT,
        playerIds: [b.uid, c.uid],
        result: { kind: 'scores', scores: [2, 0] },
      },
      a.uid,
    )

    // A è il creator legittimo della partita, ma D non è un partecipante:
    // il puntatore non deve aprire l'ELO di documenti a caso.
    await expectDenied(
      updateDoc(doc(db, 'players', d.uid), {
        last_match_id: matchId,
        general_elo: 9999,
        total_games_played: 10,
        sport_details: {},
      }),
    )
  })

  it('riuso dello stesso last_match_id rifiutato (puntatore monouso)', async () => {
    const a = await createTestUser()
    const b = await createTestUser()
    await signIn(a)
    const { matchId } = await recordMatch(
      {
        sport: SPORT,
        playerIds: [a.uid, b.uid],
        result: { kind: 'scores', scores: [2, 0] },
      },
      a.uid,
    )

    // Stesso puntatore con valori ELO nuovi: `last_match_id` non risulta tra
    // le chiavi modificate → la stessa partita non può essere riapplicata.
    await expectDenied(
      updateDoc(doc(db, 'players', a.uid), {
        last_match_id: matchId,
        general_elo: 9999,
        total_games_played: 99,
        sport_details: { tennis: { punteggio: 9999 } },
      }),
    )
  })
})

describe('regole: economia congelata', () => {
  it('cambio `lire` rifiutato (anche con partita valida)', async () => {
    const a = await createTestUser()
    const b = await createTestUser()
    await signIn(a)
    const { matchId } = await recordMatch(
      {
        sport: SPORT,
        playerIds: [a.uid, b.uid],
        result: { kind: 'scores', scores: [2, 0] },
      },
      a.uid,
    )

    // Self-update: è consentita solo l'anagrafica (nome/cognome).
    await expectDenied(updateDoc(doc(db, 'players', a.uid), { lire: 999_999 }))
    // Update con partita valida ma `lire` tra le chiavi modificate.
    await expectDenied(
      updateDoc(doc(db, 'players', a.uid), {
        lire: 999_999,
        last_match_id: matchId,
        general_elo: 600,
        total_games_played: 1,
        sport_details: {},
      }),
    )
    const unchanged = await getDoc<{ lire: number }>(`players/${a.uid}`)
    expect(unchanged?.lire).not.toBe(999_999)
  })

  it('cambio `mail` rifiutato', async () => {
    const a = await createTestUser()
    await signIn(a)
    await expectDenied(
      updateDoc(doc(db, 'players', a.uid), { mail: 'avversario@sportify.test' }),
    )
  })

  it('scrittura su bets rifiutata (solo Cloud Functions)', async () => {
    const a = await createTestUser()
    await signIn(a)
    await expectDenied(
      addDoc(collection(db, 'bets'), {
        playerId: a.uid,
        creator: a.uid,
        sport: 'tennis',
        betAmount: 100,
        status: 'pending',
      }),
    )
  })

  it('scrittura su banco rifiutata (sola lettura per i client)', async () => {
    const a = await createTestUser()
    await signIn(a)
    await expectDenied(updateDoc(doc(db, 'banco', 'stats'), { Guadagno: 1 }))
  })
})

describe('regole: non autenticato', () => {
  it('lettura di un profilo rifiutata senza login', async () => {
    const a = await createTestUser()
    await expectDenied(clientGetDoc(doc(db, 'players', a.uid)))
  })

  it('update giocatore rifiutato senza login', async () => {
    const a = await createTestUser()
    await expectDenied(
      updateDoc(doc(db, 'players', a.uid), { general_elo: 9999 }),
    )
  })

  it('creazione partita rifiutata senza login', async () => {
    await expectDenied(
      addDoc(collection(db, 'matches'), {
        sport: 'tennis',
        creator: 'chiunque',
        players: [],
      }),
    )
  })
})