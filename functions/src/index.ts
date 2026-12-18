/**
 * Sportify Cloud Functions (runtime nodejs22, piano Blaze richiesto).
 *
 * - `placeBet`      callable: unica via per scommettere (quote ricalcolate
 *                   server-side, addebito atomico delle lire).
 * - `settleBets`    callable: backfill idempotente delle scommesse pendenti.
 * - `onMatchCreated` trigger Firestore: liquidazione automatica alla creazione
 *                   di una partita (nessuna partita in pareggio non liquid).
 */
import { onCall } from 'firebase-functions/v2/https'
import { onDocumentCreated } from 'firebase-functions/v2/firestore'
import { logger } from 'firebase-functions'
import { placeBet } from './place-bet.js'
import { settleMatchOnCreate, settleAllPendingBets } from './settle.js'

export { placeBet }

export const settleBets = onCall(async () => {
  const result = await settleAllPendingBets()
  logger.info('settleBets', result)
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
