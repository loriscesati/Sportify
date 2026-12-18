import { describe, expect, it } from 'vitest'
import { FnError, fnErrorMessage } from './errors'

/** Stub dell'errore rilanciato da `callFn`: basta `status` e `message`. */
function fnError(status: number, message: string): unknown {
  return new FnError(status, `http-${status}`, message)
}

describe('fnErrorMessage', () => {
  it('passa through dei messaggi di business delle function', () => {
    expect(fnErrorMessage(fnError(400, 'Sport non trovato: briscola'))).toBe('Sport non trovato: briscola')
    expect(fnErrorMessage(fnError(412, 'Saldo insufficiente: hai 50 lire'))).toBe('Saldo insufficiente: hai 50 lire')
  })

  it('fallback italiano se il messaggio di business è vuoto', () => {
    expect(fnErrorMessage(fnError(400, ''))).toBe('Operazione non valida. Riprova.')
    expect(fnErrorMessage(fnError(412, ''))).toBe('Operazione non valida. Riprova.')
  })

  it('mappa gli status di trasporto in italiano', () => {
    expect(fnErrorMessage(fnError(401, 'Devi essere autenticato'))).toBe(
      'Devi essere autenticato per effettuare questa Operazione.',
    )
    expect(fnErrorMessage(fnError(403, 'forbidden'))).toBe('Non hai i permessi per effettuare questa Operazione.')
    expect(fnErrorMessage(fnError(404, 'Not Found'))).toBe(
      'Servizio non disponibile o non ancora attivo. Riprova più tardi.',
    )
    expect(fnErrorMessage(fnError(408, 'Timeout'))).toBe(
      'Il server non ha risposto in tempo. Controlla la connessione e riprova.',
    )
    expect(fnErrorMessage(fnError(429, 'Too Many Requests'))).toBe(
      'Troppe richieste in poco tempo. Attendi un momento e riprova.',
    )
    expect(fnErrorMessage(fnError(500, 'Errore interno del server'))).toBe(
      'Errore interno del server. Riprova più tardi.',
    )
    expect(fnErrorMessage(fnError(503, 'Service Unavailable'))).toBe(
      'Servizio temporaneamente non raggiungibile. Riprova più tardi.',
    )
  })

  it('errori di rete e status sconosciuti → messaggio generico', () => {
    expect(fnErrorMessage(new FnError(418, 'http-418', 'raw english'))).toBe('Errore inatteso. Riprova più tardi.')
    expect(fnErrorMessage(new Error('Network request failed'))).toBe('Errore inatteso. Riprova più tardi.')
    expect(fnErrorMessage(undefined)).toBe('Errore inatteso. Riprova più tardi.')
    expect(fnErrorMessage('boom')).toBe('Errore inatteso. Riprova più tardi.')
    expect(fnErrorMessage({ status: '42' })).toBe('Errore inatteso. Riprova più tardi.')
  })
})
