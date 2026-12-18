/**
 * Sportify Cloud Functions (runtime nodejs22, piano Blaze richiesto).
 *
 * - `placeBet`      callable: unica via per scommettere (quote ricalcolate
 *                   server-side, addebito atomico delle lire).
 * - `settleBets`    callable: backfill idempotente delle scommesse pendenti.
 * - `onMatchCreated` trigger Firestore: liquidazione automatica alla creazione
 *                   di una partita (nessuna partita in pareggio non liquid).
 */
import { HttpsError, onCall } from 'firebase-functions/v2/https'
import { onDocumentCreated } from 'firebase-functions/v2/firestore'
import { logger } from 'firebase-functions'
import { placeBet } from './place-bet.js'
import { settleMatchOnCreate, settleAllPendingBets } from './settle.js'

export { placeBet }

export const settleBets = onCall(async (request) => {
  // Backfill idempotente: richiede autenticazione (anche se non muta dati
  // oltre a scommesse già liquidabili dai trigger, evita abusi anonimi).
  // firebase-functions v6: l'auth viaggia dentro request.auth (niente context).
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Devi essere autenticato')
  }
  const result = await settleAllPendingBets()
  logger.info('settleBets', { uid: request.auth.uid, ...result })
  return result
})

export const onMatchCreated = onDocumentCreated('matches/{matchId}', async (event) => {
  const matchId = event.params.matchId
  if (!matchId) return
  try {
    await settleMatchOnCreate(matchId)
  } catch (err) {
    // Non blocca mai la scrittura della partita: al massimo resta del backlog,
    // recuperabile con il callable `settleBets`.
    logger.error('onMatchCreated: errore liquidazione', { matchId, err })
  }
})
