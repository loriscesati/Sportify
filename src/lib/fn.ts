/**
 * Client HTTP per le Netlify Functions (sostituiscono i callable Firebase:
 * senza piano Blaze non ci sono Cloud Functions). In produzione il sito è
 * servito da Netlify, quindi le function sono same-origin sotto
 * `/.netlify/functions/*`; `VITE_FUNCTIONS_URL` (opzionale) permette di
 * puntarle altrove (es. `netlify dev` su un'altra porta).
 *
 * Contratto (vedi netlify/functions/lib/http.ts):
 *   POST body JSON → 200 `{ ok: true, data }`
 *                  → errore `{ ok: false, code, message }` (400/401/412/500)
 *
 * Gli errori del server vengono rilanciati come `FnError` (status HTTP +
 * code + message): la mappatura nei messaggi italiani è in `errors.ts`.
 */
import { FnError } from './errors'
import { auth } from './firebase'

const BASE = (import.meta.env.VITE_FUNCTIONS_URL as string | undefined)?.replace(/\/+$/, '') ?? ''

interface FnPayload {
  ok?: unknown
  data?: unknown
  code?: unknown
  message?: unknown
}

export async function callFn<T>(name: 'place-bet' | 'settle-bets', body: unknown): Promise<T> {
  const user = auth.currentUser
  const token = user ? await user.getIdToken() : null
  const res = await fetch(`${BASE}/.netlify/functions/${name}`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
    },
    body: JSON.stringify(body ?? {}),
  })

  let payload: FnPayload | null = null
  try {
    payload = (await res.json()) as FnPayload
  } catch {
    // Risposta non JSON (es. pagina HTML di errore): lo status HTTP basta.
  }

  const okFlag = payload !== null && payload.ok === true
  if (res.ok && okFlag) {
    return (payload as FnPayload).data as T
  }

  const code = payload !== null && typeof payload.code === 'string' ? payload.code : `http-${res.status}`
  const message = payload !== null && typeof payload.message === 'string' ? payload.message : ''
  throw new FnError(res.status, code, message)
}
