/**
 * Helper HTTP condivisi dalle Netlify Functions.
 *
 * Formato risposta (contratto col client, vedi `src/lib/errors.ts`):
 * - successo: 200 `{ ok: true, data }`
 * - errore:   `{ ok: false, code, message }` con status:
 *     400 `invalid-argument`      → input non valido (messaggio grezzo al client)
 *     401 `unauthenticated`       → token assente/non valido
 *     412 `failed-precondition`   → precondizione di business (es. saldo)
 *     500 `internal`              → errore inatteso
 */
import { auth } from './admin.js'

/** Evento HTTP come arriva alle Netlify Functions (stile event/context). */
export interface FnEvent {
  httpMethod?: string
  headers?: Record<string, string | undefined>
  body?: string | null
}

export interface FnResponse {
  statusCode: number
  headers: { 'Content-Type': string }
  body: string
}

/** Errore con status HTTP + codice "stile Firebase Functions" per il client. */
export class HttpError extends Error {
  readonly statusCode: number
  readonly code: string
  constructor(statusCode: number, code: string, message: string) {
    super(message)
    this.name = 'HttpError'
    this.statusCode = statusCode
    this.code = code
  }
}

export function badRequest(message: string): HttpError {
  return new HttpError(400, 'invalid-argument', message)
}

export function failedPrecondition(message: string): HttpError {
  return new HttpError(412, 'failed-precondition', message)
}

function respond(statusCode: number, payload: unknown): FnResponse {
  return {
    statusCode,
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(payload),
  }
}

export function ok(data: unknown): FnResponse {
  return respond(200, { ok: true, data })
}

/** Converte un errore (HttpError o inatteso) nella risposta di errore standard. */
export function fail(err: unknown): FnResponse {
  if (err instanceof HttpError) {
    console.error('fn: errore gestito', { code: err.code, message: err.message })
    return respond(err.statusCode, { ok: false, code: err.code, message: err.message })
  }
  console.error('fn: errore inatteso', err)
  return respond(500, { ok: false, code: 'internal', message: 'Errore interno del server' })
}

/** Body JSON (assente → oggetto vuoto; malformato → 400). */
export function parseJsonBody<T>(event: FnEvent): T {
  if (!event.body) return {} as T
  try {
    return JSON.parse(event.body) as T
  } catch {
    throw badRequest('Body non valido (JSON atteso)')
  }
}

/**
 * Verifica il Bearer token (ID token Firebase) e restituisce l'uid.
 * Sull'emulator Auth i token non sono firmati e l'Admin SDK li verifica
 * localmente (vedi `FIREBASE_AUTH_EMULATOR_HOST`).
 */
export async function requireUid(event: FnEvent): Promise<string> {
  const header = event.headers?.authorization ?? event.headers?.Authorization ?? ''
  const match = /^Bearer\s+(.+)$/i.exec(header.trim())
  if (!match) throw new HttpError(401, 'unauthenticated', 'Devi essere autenticato')
  try {
    const decoded = await auth.verifyIdToken(match[1])
    return decoded.uid
  } catch {
    throw new HttpError(401, 'unauthenticated', 'Devi essere autenticato')
  }
}
