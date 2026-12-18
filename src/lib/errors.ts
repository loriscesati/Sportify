/**
 * Mappatura degli errori dei callable Firebase in messaggi italiani chiari.
 *
 * I callable di Sportify lanciano errori con `code` nel formato
 * `functions/<status>` (FirebaseError lato client) e, per i casi di
 * business, `message` già in italiano (input non valido, saldo
 * insufficiente, ...). Quei messaggi vengono mostrati così come sono;
 * i codici "di trasporto" (rete, timeout, autenticazione, funzione non
 * deployata) ricevono un messaggio italiano generico invece del testo
 * tecnico in inglese dell'SDK.
 */

const GENERIC = 'Errore inatteso. Riprova più tardi.'

export function callableErrorMessage(err: unknown): string {
  const code =
    typeof (err as { code?: unknown } | null | undefined)?.code === 'string'
      ? (err as { code: string }).code
      : ''
  const message =
    typeof (err as { message?: unknown } | null | undefined)?.message === 'string'
      ? (err as { message: string }).message
      : ''

  switch (code) {
    // Errori di business dei nostri callable: messaggio italiano già pronto.
    case 'functions/invalid-argument':
    case 'functions/failed-precondition':
      return message || 'Operazione non valida. Riprova.'
    case 'functions/unauthenticated':
      return 'Devi essere autenticato per effettuare questa operazione.'
    case 'functions/permission-denied':
      return 'Non hai i permessi per effettuare questa operazione.'
    case 'functions/not-found':
      return 'Servizio non disponibile o non ancora attivo. Riprova più tardi.'
    case 'functions/deadline-exceeded':
      return 'Il server non ha risposto in tempo. Controlla la connessione e riprova.'
    case 'functions/unavailable':
      return 'Servizio temporaneamente non raggiungibile. Riprova più tardi.'
    case 'functions/resource-exhausted':
      return 'Troppe richieste in poco tempo. Attendi un momento e riprova.'
    case 'functions/internal':
      return 'Errore interno del server. Riprova più tardi.'
    default:
      // Errore non-Functions (SDK, rete non callable) o codice sconosciuto:
      // il testo grezzo spesso è in inglese → messaggio generico.
      return GENERIC
  }
}