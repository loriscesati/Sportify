/**
 * Helper dei test di integrazione sugli emulator (Fase N: le Netlify
 * Functions sostituiscono le Cloud Functions — niente più emulator
 * functions, gli handler vengono invocati IN-PROCESS dentro vitest).
 *
 * Ordine degli import: `./test-env` DEVE restare per primo — imposta le
 * env degli emulator prima che `lib/admin.ts` (importato dagli handler)
 * inizializzi firebase-admin.
 */
import './test-env'
import { getFirestore, Timestamp } from 'firebase-admin/firestore'
import placeBetHandler from '../../../netlify/functions/place-bet.js'
import settleBetsHandler from '../../../netlify/functions/settle-bets.js'
import type { FnEvent, FnResponse } from '../../../netlify/functions/lib/http.js'

const AUTH_HOST = process.env.FIREBASE_AUTH_EMULATOR_HOST ?? '127.0.0.1:9099'
export const TEST_PASSWORD = 'SportifyTest!2026'
const DAY_MS = 86_400_000

// L'app Admin SDK è inizializzata una sola volta da lib/admin.ts (projectId
// 'demo-sportify' quando c'è FIRESTORE_EMULATOR_HOST): qui ci limitiamo a
// prenderne il riferimento.
export const adminDb = getFirestore()

export interface TestUser {
  uid: string
  email: string
  idToken: string
  nome: string
  cognome: string
  /** Lire iniziali del documento players/{uid}. */
  lire: number
}

let userCounter = 0

/**
 * Crea un utente sull'emulator Auth (REST signUp: uid + idToken in una
 * chamada) e semina il documento `players/{uid}` con le lire richieste.
 */
export async function createTestUser(opts: { lire?: number; sportElo?: Record<string, number> } = {}): Promise<TestUser> {
  userCounter += 1
  const email = `test-${Date.now()}-${userCounter}@sportify.test`
  const res = await fetch(
    `http://${AUTH_HOST}/identitytoolkit.googleapis.com/v1/accounts:signUp?key=fake-api-key`,
    {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email, password: TEST_PASSWORD, returnSecureToken: true }),
    },
  )
  if (!res.ok) {
    throw new Error(`Auth emulator signUp fallito (${res.status}): ${await res.text()}`)
  }
  const { localId, idToken } = (await res.json()) as { localId: string; idToken: string }
  const lire = opts.lire ?? 1_000
  const nome = 'Test'
  const cognome = `User${userCounter}`
  const sportDetails: Record<string, { punteggio: number }> = {}
  for (const [sport, punteggio] of Object.entries(opts.sportElo ?? {})) {
    sportDetails[sport] = { punteggio }
  }
  await adminDb.doc(`players/${localId}`).set({
    nome,
    cognome,
    mail: email,
    lire,
    general_elo: 500,
    total_games_played: 0,
    sport_details: sportDetails,
  })
  return { uid: localId, email, idToken, nome, cognome, lire }
}

export interface CallableResult<T = Record<string, unknown>> {
  ok: boolean
  /** Payload `data` della function (solo se ok). */
  result?: T
  /** Codice di errore (es. 'invalid-argument'), kebab-case come sul wire. */
  status?: string
  message?: string
}

/** Handler delle Netlify Functions, invocabili in-process nei test. */
const HANDLERS: Record<string, (event: FnEvent) => Promise<FnResponse>> = {
  'place-bet': placeBetHandler,
  // Nomi storici dei callable Firebase: i test li usano ancora.
  placeBet: placeBetHandler,
  'settle-bets': settleBetsHandler,
  settleBets: settleBetsHandler,
}

/**
 * Invoca una Netlify Function IN-PROCESS (niente più emulator functions):
 * costruisce l'evento HTTP come arriverebbe a Netlify e ne interpreta la
 * risposta `{ ok, data }` / `{ ok: false, code, message }`.
 */
export async function callFunction<T = Record<string, unknown>>(
  name: string,
  data: unknown,
  idToken?: string,
): Promise<CallableResult<T>> {
  const handler = HANDLERS[name]
  if (!handler) throw new Error(`callFunction: funzione sconosciuta nei test: ${name}`)
  const event: FnEvent = {
    httpMethod: 'POST',
    headers: {
      'content-type': 'application/json',
      ...(idToken ? { authorization: `Bearer ${idToken}` } : {}),
    },
    body: JSON.stringify(data ?? {}),
  }
  const res = await handler(event)
  const payload = JSON.parse(res.body) as
    | { ok: true; data: T }
    | { ok: false; code: string; message: string }
  if (res.statusCode === 200 && payload.ok === true) {
    return { ok: true, result: payload.data }
  }
  if (payload.ok === false) {
    return { ok: false, status: payload.code, message: payload.message }
  }
  return { ok: false, status: String(res.statusCode), message: `HTTP ${res.statusCode}` }
}

/** Svuota le collezioni usate dai test (l'emulator persiste tra i file). */
export async function resetFirestore(): Promise<void> {
  for (const col of ['players', 'matches', 'bets', 'sports']) {
    const snap = await adminDb.collection(col).get()
    if (snap.empty) continue
    const batch = adminDb.batch()
    snap.docs.forEach((d) => batch.delete(d.ref))
    await batch.commit()
  }
  await adminDb.doc('banco/stats').delete()
}

export async function seedSport(
  name: string,
  eloType: 'oneVsOne' | 'freeForAll' = 'oneVsOne',
  scoreType = 'simple',
): Promise<string> {
  const ref = await adminDb.collection('sports').add({ name, eloType, scoreType })
  return ref.id
}

/** Config quote su `banco/stats` (stessi default del modulo puro). */
export async function seedBanco(overrides: Record<string, unknown> = {}): Promise<void> {
  await adminDb.doc('banco/stats').set({
    houseEdgePercentage: 0.05,
    historicalEloAdjustment: 50,
    recencyDecayFactor: 0.05,
    ...overrides,
  })
}

export interface MatchFields {
  sport: string
  team1: string[]
  team2: string[]
  winnerId: string
  type?: string
  date?: Date
}

/** Crea una partita (la liquidazione delle bet è esplicita: `settleBets`). */
export async function seedMatch(fields: MatchFields): Promise<string> {
  // `date` va estratto: lo spread finale non deve sovrascrivere il Timestamp
  // con la Date grezza (il serializer la convertirebbe comunque, ma così
  // l'intento è esplicito e il sort per data nei test resta affidabile).
  const { date, ...rest } = fields
  const ref = await adminDb.collection('matches').add({
    type: 'oneVsOne',
    date: Timestamp.fromDate(date ?? new Date()),
    ...rest,
  })
  return ref.id
}

/**
 * Storico di scontri diretti 1v1 tra due giocatori: la quota 1v1 è
 * disponibile solo con almeno 5 partite (MIN_H2H_MATCHES).
 */
export async function seedHistoryMatches(
  p1: string,
  p2: string,
  sport: string,
  count = 5,
  p1Wins = Math.ceil(count / 2),
): Promise<void> {
  for (let i = 0; i < count; i++) {
    await seedMatch({
      sport,
      team1: [p1],
      team2: [p2],
      winnerId: i < p1Wins ? 'Team1' : 'Team2',
      date: new Date(Date.now() - (count - i) * DAY_MS),
    })
  }
}

export async function getDoc<T = Record<string, unknown>>(path: string): Promise<T | null> {
  const snap = await adminDb.doc(path).get()
  return snap.exists ? (snap.data() as T) : null
}
