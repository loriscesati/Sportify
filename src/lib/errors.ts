/**
 * Mappatura degli errori delle Netlify Functions in messaggi italiani chiari.
 *
 * `callFn` (`fn.ts`) rilancia gli errori del server come `FnError` con lo
 * status HTTP e, per i casi di business, `message` già in italiano (input non
 * valido, saldo insufficiente, ...): quei messaggi vengono mostrati così come
 * sono; gli status "di trasporto" (rete, timeout, servizio non attivo)
 * ricevono un messaggio italiano fisso invece del testo tecnico in inglese.
 */

const GENERIC = 'Errore inatteso. Riprova più tardi.'

/** Messaggio unico per "sei offline" (scritture impossibili, letture stale). */
const OFFLINE = 'Sei offline: connessione non disponibile. Riattiva la rete e riprova.'

/** true se il browser dichiara di non avere connettività (in node: false). */
function isOffline(): boolean {
  return typeof navigator !== 'undefined' && navigator.onLine === false
}

/** Errore rilanciato dal client delle Netlify Functions (vedi `fn.ts`). */
export class FnError extends Error {
  readonly status: number
  readonly code: string
  constructor(status: number, code: string, message: string) {
    super(message)
    this.name = 'FnError'
    this.status = status
    this.code = code
  }
}

export function fnErrorMessage(err: unknown): string {
  const status =
    typeof (err as { status?: unknown } | null | undefined)?.status === 'number'
      ? (err as { status: number }).status
      : 0
  const message =
    typeof (err as { message?: unknown } | null | undefined)?.message === 'string'
      ? (err as { message: string }).message
      : ''

  switch (status) {
    // Errori di business delle nostre function: messaggio italiano già pronto.
    case 400: // invalid-argument
    case 412: // failed-precondition (es. saldo insufficiente)
      return message || 'Operazione non valida. Riprova.'
    case 401:
      return 'Devi essere autenticato per effettuare questa Operazione.'
    case 403:
      return 'Non hai i permessi per effettuare questa Operazione.'
    case 404:
      return 'Servizio non disponibile o non ancora attivo. Riprova più tardi.'
    case 408:
      return 'Il server non ha risposto in tempo. Controlla la connessione e riprova.'
    case 429:
      return 'Troppe richieste in poco tempo. Attendi un momento e riprova.'
    case 500:
      return 'Errore interno del server. Riprova più tardi.'
    case 503:
      return 'Servizio temporaneamente non raggiungibile. Riprova più tardi.'
    default:
      // Errore di rete (fetch rifiutato), status sconosciuto o assente:
      // offline → messaggio dedicato; altrimenti il generico (il testo
      // grezzo è spesso in inglese).
      if (isOffline()) return OFFLINE
      return GENERIC
  }
}

/**
 * Messaggi italiani per gli errori di letture/scritture Firestore dirette
 * (i messaggi grezzi del SDK sono in inglese, es. "ERROR (code='unavailable')"
 * o "Firebase: Error (auth/network-request-failed)"). Le pagine li usano per
 * gli stati di errore; i messaggi di business delle Netlify Functions passano
 * invece da `fnErrorMessage`.
 */
export function dataErrorMessage(err: unknown): string {
  if (isOffline()) return OFFLINE
  const code = (err as { code?: string } | null | undefined)?.code ?? ''
  if (code.includes('permission-denied')) {
    return 'Non hai i permessi per completare questa Operazione.'
  }
  return 'Operazione non riuscita. Riprova più tardi.'
}
