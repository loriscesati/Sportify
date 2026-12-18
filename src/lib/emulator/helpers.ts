import { initializeApp } from 'firebase-admin/app'
import { getFirestore, Timestamp } from 'firebase-admin/firestore'

// Le porte sono fissate in firebase.json (auth 9099, firestore 8080,
// functions 5001): se `emulators:exec` non ha esportato le env, le usiamo
// come default — l'admin SDK NON deve mai puntare al progetto reale.
process.env.FIRESTORE_EMULATOR_HOST ??= '127.0.0.1:8080'

export const PROJECT_ID = 'demo-sportify'
const AUTH_HOST = process.env.FIREBASE_AUTH_EMULATOR_HOST ?? '127.0.0.1:9099'
const FUNCTIONS_BASE =
  process.env.FUNCTIONS_EMULATOR_BASE ?? `http://127.0.0.1:5001/${PROJECT_ID}/us-central1`
export const TEST_PASSWORD = 'SportifyTest!2026'
const DAY_MS = 86_400_000

initializeApp({ projectId: PROJECT_ID })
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
  /** Payload `result` della callable (solo se ok). */
  result?: T
  /** Codice HttpsError (es. 'invalid-argument') o HTTP status. */
  status?: string
  message?: string
}

/** Chiama una callable sull'emulator functions (HTTP, shape `{data}`). */
export async function callFunction<T = Record<string, unknown>>(
  name: string,
  data: unknown,
  idToken?: string,
): Promise<CallableResult<T>> {
  const res = await fetch(`${FUNCTIONS_BASE}/${name}`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      ...(idToken ? { Authorization: `Bearer ${idToken}` } : {}),
    },
    body: JSON.stringify({ data }),
  })
  const body = (await res.json().catch(() => ({}))) as {
    result?: T
    error?: { status?: string; message?: string }
  }
  if (res.ok) return { ok: true, result: body.result }
  return {
    ok: false,
    // L'emulator REST risponde con i codici HttpsError in forma SCREAMING_SNAKE
    // (es. INVALID_ARGUMENT); il client SDK li normalizza in kebab-case
    // (es. invalid-argument) → normalizziamo anche qui per avere lo stesso
    // comportamento del client reale.
    status: normalizeStatus(body.error?.status) ?? String(res.status),
    message: body.error?.message ?? `HTTP ${res.status}`,
  }
}

function normalizeStatus(status: string | undefined): string | undefined {
  if (!status) return undefined
  return status.toLowerCase().replace(/_/g, '-')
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

/** Crea una partita (innesca il trigger onMatchCreated se decide un vincitore). */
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
 * Lascia completare i trigger async (onMatchCreated) innescati dalle scritture
 * precedenti. L'emulator non espone un flush deterministico, ma i trigger
 * terminano in ~5-130ms: 2s sono un margine ampio. Serve nei test che
 * creano partite e POI scommesse pendenti coincidenti, altrimenti il trigger
 * liquida la scommessa prima del callable sotto test (race non deterministica).
 */
export async function awaitFlush(ms = 2_000): Promise<void> {
  await new Promise((resolve) => setTimeout(resolve, ms))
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
  // Le partite storiche hanno un vincitore: i loro trigger onMatchCreated
  // devono COMPLETARE prima che il test crei scommesse pendenti su quelle
  // stesse squadre, altrimenti le liquidano di sorpresa (e, tra un test e
  // l'altro, dopo il reset → errori NOT_FOUND sui players cancellati).
  await awaitFlush()
}

export async function getDoc<T = Record<string, unknown>>(path: string): Promise<T | null> {
  const snap = await adminDb.doc(path).get()
  return snap.exists ? (snap.data() as T) : null
}

/** Attende che `fn` restituisca un valore diverso da undefined (trigger async). */
export async function waitFor<T>(
  fn: () => Promise<T | undefined>,
  { timeout = 20_000, interval = 250 }: { timeout?: number; interval?: number } = {},
): Promise<T> {
  const start = Date.now()
  for (;;) {
    const value = await fn()
    if (value !== undefined) return value
    if (Date.now() - start > timeout) {
      throw new Error(`waitFor: timeout dopo ${timeout}ms`)
    }
    await new Promise((resolve) => setTimeout(resolve, interval))
  }
}
