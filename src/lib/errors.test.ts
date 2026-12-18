import { describe, expect, it } from 'vitest'
import { callableErrorMessage } from './errors'

/** Stub di FirebaseError: basta `code` e `message`. */
function fnError(code: string, message: string): unknown {
  return { code, message, name: 'FirebaseError' }
}

describe('callableErrorMessage', () => {
  it('passa through dei messaggi di business dei nostri callable', () => {
    expect(callableErrorMessage(fnError('functions/invalid-argument', 'Sport non trovato: briscola'))).toBe(
      'Sport non trovato: briscola',
    )
    expect(callableErrorMessage(fnError('functions/failed-precondition', 'Saldo insufficiente: hai 50 lire'))).toBe(
      'Saldo insufficiente: hai 50 lire',
    )
  })

  it('fallback italiano se il messaggio di business è vuoto', () => {
    expect(callableErrorMessage(fnError('functions/invalid-argument', ''))).toBe('Operazione non valida. Riprova.')
    expect(callableErrorMessage(fnError('functions/failed-precondition', ''))).toBe('Operazione non valida. Riprova.')
  })

  it('mappa i codici di trasporto in italiano', () => {
    expect(callableErrorMessage(fnError('functions/unauthenticated', 'Devi essere autenticato'))).toBe(
      'Devi essere autenticato per effettuare questa operazione.',
    )
    expect(callableErrorMessage(fnError('functions/permission-denied', 'Missing or insufficient permissions.'))).toBe(
      'Non hai i permessi per effettuare questa operazione.',
    )
    expect(callableErrorMessage(fnError('functions/not-found', 'Function placeBet (us-central1) not found'))).toBe(
      'Servizio non disponibile o non ancora attivo. Riprova più tardi.',
    )
    expect(
      callableErrorMessage(fnError('functions/deadline-exceeded', 'Deadline is exceeded')),
    ).toBe('Il server non ha risposto in tempo. Controlla la connessione e riprova.')
    expect(callableErrorMessage(fnError('functions/unavailable', 'Service is temporarily unavailable'))).toBe(
      'Servizio temporaneamente non raggiungibile. Riprova più tardi.',
    )
    expect(callableErrorMessage(fnError('functions/resource-exhausted', 'Resource exhausted'))).toBe(
      'Troppe richieste in poco tempo. Attendi un momento e riprova.',
    )
    expect(callableErrorMessage(fnError('functions/internal', 'Internal error'))).toBe(
      'Errore interno del server. Riprova più tardi.',
    )
  })

  it('codici sconosciuti ed errori non-Functions → messaggio generico', () => {
    expect(callableErrorMessage(fnError('functions/whatever', 'raw english'))).toBe(
      'Errore inatteso. Riprova più tardi.',
    )
    expect(callableErrorMessage(new Error('Network request failed'))).toBe('Errore inatteso. Riprova più tardi.')
    expect(callableErrorMessage(undefined)).toBe('Errore inatteso. Riprova più tardi.')
    expect(callableErrorMessage('boom')).toBe('Errore inatteso. Riprova più tardi.')
    expect(callableErrorMessage({ code: 42 })).toBe('Errore inatteso. Riprova più tardi.')
  })
})