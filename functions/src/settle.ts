/**
 * Liquidazione scommesse — porting di `_resolvePendingBets`
 * (VecchiaApp/lib/services/player_service.dart) con i fix:
 *
 * 1. Il vincitore si legge da `winnerId` ('Team1' | 'Team2'), mai da
 *    `winner`: la vecchia app leggeva un campo mai scritto, quindi le
 *    scommesse su partite 1v1 non venivano quasi mai liquidate.
 * 2. Le 1v1 legacy non hanno il campo `type`: qui non serve filtrare per
 *    tipo, si confrontano le squadre (uguaglianza come insieme, anche
 *    con orientamento invertito).
 * 3. I pareggi (`winnerId === ''`, possibili nelle partite 1v1 nuove)
 *    NON liquidano: le scommesse restano `pending`.
 *
 * Idempotente: opera solo su scommesse `status == 'pending'` e aggiorna
 * ogni scommessa in una transazione (scommessa + Lire del giocatore +
 * statistiche del banco). Trigger: creazione di una partita; il callable
 * `settleBets` fa backfill delle scommesse pendenti su partite già decise.
 */
import { FieldValue } from 'firebase-admin/firestore'
import { logger } from 'firebase-functions'
import { db } from './admin.js'

interface BetDoc {
  playerId?: string
  sport?: string
  team1?: string[]
  team2?: string[]
  predictedWinner?: string
  betAmount?: number
  odds?: number
  status?: string
}

interface MatchDoc {
  sport?: string
  team1?: string[]
  team2?: string[]
  winnerId?: string
  date?: { toDate?: () => Date }
}

/** Serializza un Error in modo utile nei log (message/stack sono non-enumerable). */
function serializeError(err: unknown): { errMessage: string; errStack?: string } {
  if (err instanceof Error) {
    return { errMessage: err.message, ...(err.stack ? { errStack: err.stack } : {}) }
  }
  return { errMessage: String(err) }
}

function sameTeam(a?: string[], b?: string[]): boolean {
  if (!Array.isArray(a) || !Array.isArray(b) || a.length !== b.length) return false
  const sb = new Set(b)
  return a.every((x) => sb.has(x)) && new Set(a).size === a.length
}

/** Orientamento della scommessa rispetto alla partita: dritto o invertito. */
function orientation(bet: BetDoc, match: MatchDoc): 'straight' | 'swapped' | null {
  if (sameTeam(bet.team1, match.team1) && sameTeam(bet.team2, match.team2)) return 'straight'
  if (sameTeam(bet.team1, match.team2) && sameTeam(bet.team2, match.team1)) return 'swapped'
  return null
}

/** La scommessa è vinta? `null` se predizione non riconosciuto. */
function betWon(bet: BetDoc, match: MatchDoc, ori: 'straight' | 'swapped'): boolean | null {
  const pw =
    bet.predictedWinner === 'team1' ? 'Team1' : bet.predictedWinner === 'team2' ? 'Team2' : bet.predictedWinner
  if (pw !== 'Team1' && pw !== 'Team2') return null
  const betTeam1Wins =
    (ori === 'straight' && match.winnerId === 'Team1') || (ori === 'swapped' && match.winnerId === 'Team2')
  return (pw === 'Team1') === betTeam1Wins
}

/**
 * Liquidazione di una singola scommessa pendente contro una partita già
 * disputata: ogni scommessa ha la propria transazione (scommessa + lire del
 * giocatore + statistiche del banco), così un errore non blocca le altre.
 */
async function settleBetAgainstMatch(betId: string, bet: BetDoc, match: MatchDoc): Promise<'won' | 'lost'> {
  const ori = orientation(bet, match)
  if (!ori) throw new Error('squadre non corrispondenti')
  const won = betWon(bet, match, ori)
  if (won === null) throw new Error('predictedWinner non valido')

  const betAmount = bet.betAmount ?? 0
  const odds = bet.odds ?? 0
  const payout = won ? Math.floor(betAmount * odds) : 0
  // La casa incassa la scommessa persa; su quella vinta incassa la differenza.
  const systemGainLoss = betAmount - payout

  await db.runTransaction(async (tx) => {
    const betRef = db.doc(`bets/${betId}`)
    const bancoRef = db.doc('banco/stats')
    // Firestore vieta letture DOPO una scrittura nella stessa transazione:
    // eseguiamo quindi tutte le letture prima di qualsiasi scrittura.
    const betSnap = await tx.get(betRef)
    const bancoSnap = await tx.get(bancoRef)
    const current = betSnap.data() as BetDoc | undefined
    // Idempotenza: dentro la transazione lo stato dev'essere ancora pending.
    if (!betSnap.exists || current?.status !== 'pending') return

    const stats = (bancoSnap.data() ?? {}) as Record<string, unknown>
    const oldMedia = typeof stats.MediaGuadagno === 'number' ? stats.MediaGuadagno : systemGainLoss

    tx.update(betRef, { status: won ? 'won' : 'lost', settledAt: FieldValue.serverTimestamp() })

    if (won && bet.playerId) {
      tx.update(db.doc(`players/${bet.playerId}`), { lire: FieldValue.increment(payout) })
    }

    tx.set(
      bancoRef,
      {
        Guadagno: FieldValue.increment(systemGainLoss),
        TotalScommesseRisolte: FieldValue.increment(1),
        ImportoTotaleScommesso: FieldValue.increment(betAmount),
        MediaGuadagno: (oldMedia * 3 + systemGainLoss) / 4,
        ScommesseVinte: FieldValue.increment(won ? 1 : 0),
        ScommessePerse: FieldValue.increment(won ? 0 : 1),
      },
      { merge: true },
    )
  })
  return won ? 'won' : 'lost'
}

/**
 * Trigger: appena nasce una partita, liquidia le scommesse pendenti sullo
 * stesso sport le cui squadre corrispondono (anche invertite). Le partite
 * terminate in pareggio (`winnerId === ''`) non liquidano nulla.
 */
export async function settleMatchOnCreate(matchId: string): Promise<void> {
  const matchSnap = await db.doc(`matches/${matchId}`).get()
  if (!matchSnap.exists) return
  const match = matchSnap.data() as MatchDoc
  if (match.winnerId !== 'Team1' && match.winnerId !== 'Team2') {
    logger.info('settleMatchOnCreate:pareggio, nessuna liquidazione', { matchId })
    return
  }
  if (typeof match.sport !== 'string') return

  const betsSnap = await db.collection('bets').where('status', '==', 'pending').where('sport', '==', match.sport).get()
  for (const betDoc of betsSnap.docs) {
    const bet = betDoc.data() as BetDoc
    if (!orientation(bet, match)) continue
    try {
      const outcome = await settleBetAgainstMatch(betDoc.id, bet, match)
      logger.info('scommessa liquidata', { betId: betDoc.id, outcome })
    } catch (err) {
      // Un errore su una scommessa non blocca le altre (come nella vecchia app).
      // NB: JSON.stringify(Error) === '{}' → serializziamo message/stack esplicitamente.
      logger.error('errore liquidazione', { betId: betDoc.id, ...serializeError(err) })
    }
  }
}

/**
 * Callable di backfill: per ogni scommessa `pending` cerca la partita più
 * recente già decisa con le stesse squadre e la liquidazione. Utile per le
 * scommesse ereditate dalla vecchia app (mai liquidate per il bug `winner`).
 */
export async function settleAllPendingBets(): Promise<{ settled: number; skipped: number }> {
  const betsSnap = await db.collection('bets').where('status', '==', 'pending').get()
  const matchesBySport = new Map<string, MatchDoc[]>()
  let settled = 0
  let skipped = 0

  for (const betDoc of betsSnap.docs) {
    const bet = betDoc.data() as BetDoc
    if (typeof bet.sport !== 'string' || !bet.playerId) {
      skipped++
      continue
    }
    if (!matchesBySport.has(bet.sport)) {
      const mSnap = await db.collection('matches').where('sport', '==', bet.sport).get()
      const list = mSnap.docs
        .map((d) => d.data() as MatchDoc)
        .filter((m) => m.winnerId === 'Team1' || m.winnerId === 'Team2')
        .sort((a, b) => (b.date?.toDate?.().getTime() ?? 0) - (a.date?.toDate?.().getTime() ?? 0))
      matchesBySport.set(bet.sport, list)
    }
    const match = matchesBySport
      .get(bet.sport)!
      .find((m) => orientation(bet, m) !== null)
    if (!match) {
      skipped++
      continue
    }
    try {
      // Ritorna undefined se la transazione è stata un no-op (es. scommessa
      // già liquidata da un trigger concorrente): in quel caso NON conta come
      // risolta da questa passata.
      const outcome = await settleBetAgainstMatch(betDoc.id, bet, match)
      if (outcome) settled++
      else skipped++
    } catch (err) {
      skipped++
      logger.error('errore liquidazione backfill', { betId: betDoc.id, ...serializeError(err) })
    }
  }
  return { settled, skipped }
}
