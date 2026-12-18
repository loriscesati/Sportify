/**
 * Registrazione partite su Firestore.
 *
 * `recordMatch` eseguisce la registrazione in DUE transazioni distinte:
 *
 *  FASE 1 — legge i documenti dei partecipanti (ELO attuali per lo sport),
 *           calcola i delta ELO (pure: `computeEloChanges`) e committa il
 *           documento `matches/{id}`.
 *  FASE 2 — ri-legge i partecipanti e aggiorna `players` (punteggio di
 *           sport, storico ELO, contatori, ELO generale) riferendosi alla
 *           partita appena committata tramite `last_match_id`.
 *
 * Perché due fasi e non una sola transazione? Le regole Firestore valutano
 * `get()`/`exists()` sullo STATO COMMITATO del database: un documento scritto
 * con `tx.set` dentro una transazione NON è visibile alle regole fino al
 * commit. La regola di `players` che valida l'update ELO (`isMatchResultUpdate`)
 * fa `exists(matches/{last_match_id})`; se la partita fosse scritta nella
 * stessa transazione degli update dei giocatori, la regola la vederebbe come
 * inesistente e rifiuterebbe ogni registrazione. Committare la partita in una
 * prima fase la rende visibile alla seconda.
 *
 * Rischio residuo accettato: se la Fase 2 fallisse in modo permanente (non
 * contendimento — i retry sono automatici) resterebbe una partita committata
 * senza update ELO. Non è recuperabile dal client (le regole vietano la
 * cancellazione delle partite); in pratica richiede un bug nelle regole.
 *
 * Schema del documento partita compatibile con la vecchia app:
 * - comune: `sport` (nome minuscolo), `players[]`, `eloChanges{}`,
 *   `final_score`, `date`, `createdBy`, `winnerIds[]`, `losers[]`
 * - 1v1: `team1[]`, `team2[]`, `scoreA`, `scoreB`,
 *   `winnerId: 'Team1' | 'Team2' | ''`
 * - ffa: `type: 'ffa'`, `scores{uid→int}` (se a punteggi), `winnerId`
 */
import {
  collection,
  doc,
  getDoc,
  getDocs,
  orderBy,
  query,
  runTransaction,
  serverTimestamp,
} from 'firebase/firestore'
import { db } from './firebase'
import { callFn } from './fn'
import { shortName } from './players'
import { sportElo } from './elo'
import { computeEloChanges, topScoreIndices, type MatchResult } from './match-elo'
import {
  sportKey,
  type Player,
  type Sport,
  type SportStats,
} from './types'

export interface RecordMatchInput {
  sport: Sport
  /** UID dei partecipanti (2 per il 1v1, 2+ per il FFA). */
  playerIds: string[]
  result: MatchResult
}

export interface RecordMatchOutcome {
  matchId: string
  eloChanges: Record<string, number>
}

/** Indici vincenti in base al risultato inserito. */
function winnerIndexes(
  input: RecordMatchInput,
  count: number,
): number[] {
  const { sport, result } = input
  const countdown = sport.scoreType === 'countdown'
  if (result.kind === 'winner') return [result.winnerIndex]
  if (count === 2) {
    const [a, b] = result.scores
    if (a === b) return [] // pareggio
    const aWins = countdown ? a < b : a > b
    return [aWins ? 0 : 1]
  }
  return topScoreIndices(result.scores.slice(0, count), countdown)
}

/** Stringa `final_score` per il display (compatibile col vecchio formato). */
function finalScoreString(
  input: RecordMatchInput,
  players: Player[],
  wins: Set<string>,
): string {
  const { sport, result } = input
  const oneVsOne = sport.eloType === 'oneVsOne'

  if (result.kind === 'winner') {
    return `Vince: ${shortName(players[result.winnerIndex])}`
  }

  if (oneVsOne) {
    return `${result.scores[0]} - ${result.scores[1]}`
  }

  // FFA a punteggi: ordinati dal migliore, "Nome (punti)"
  const order = players
    .map((p, i) => ({ p, score: result.scores[i] ?? 0 }))
    .sort((a, b) =>
      sport.scoreType === 'countdown' ? a.score - b.score : b.score - a.score,
    )
  return order
    .map(({ p, score }) => `${wins.has(p.id) ? '👑 ' : ''}${shortName(p)} (${score})`)
    .join(' · ')
}

/**
 * Registra una partita e aggiorna gli ELO.
 * In caso di contendimento Firestore le transazioni vengono ritentate da sole.
 */
export async function recordMatch(
  input: RecordMatchInput,
  createdByUid: string,
): Promise<RecordMatchOutcome> {
  const { sport, playerIds, result } = input
  const key = sportKey(sport.name)
  const oneVsOne = sport.eloType === 'oneVsOne'
  const matchRef = doc(collection(db, 'matches'))

  // ---- FASE 1: letture + calcolo delta + commit della partita ----
  const { deltas, winnerIds } = await runTransaction(db, async (tx) => {
    // 1. Letture: tutti i partecipanti (obbligatori e esistenti).
    const playerRefs = playerIds.map((id) => doc(db, 'players', id))
    const snaps = await Promise.all(playerRefs.map((r) => tx.get(r)))
    const players = snaps.map((s, i) => {
      if (!s.exists()) throw new Error('Giocatore non trovato nel database')
      return { ...(s.data() as Omit<Player, 'id'>), id: playerIds[i] } as Player
    })

    // 2. Delta ELO (calcolo puro sugli ELO appena letti).
    const entries = players.map((p) => ({
      id: p.id,
      elo: sportElo(p.sport_details as Record<string, SportStats> | undefined, key),
    }))
    const deltas = computeEloChanges(
      entries,
      sport.eloType,
      sport.scoreType,
      result,
    )

    // 3. Vincenti/perdenti per il documento.
    const wIdx = winnerIndexes(input, players.length)
    const winnerIds = wIdx.map((i) => players[i].id)
    const losers = players.filter((p) => !winnerIds.includes(p.id)).map((p) => p.id)
    const wins = new Set(winnerIds)

    const matchData: Record<string, unknown> = {
      sport: key,
      type: oneVsOne ? 'oneVsOne' : 'ffa',
      players: playerIds,
      winnerIds,
      losers,
      eloChanges: deltas,
      final_score: finalScoreString(input, players, wins),
      date: serverTimestamp(),
      createdBy: createdByUid,
      // `creator` è obbligatorio per le regole Firestore di sicurezza;
      // `createdBy` è mantenuto per compatibilità con la vecchia app.
      creator: createdByUid,
    }
    if (oneVsOne) {
      matchData.team1 = [players[0].id]
      matchData.team2 = [players[1].id]
      matchData.winnerId =
        winnerIds.length === 0 ? '' : winnerIds[0] === players[0].id ? 'Team1' : 'Team2'
      if (result.kind === 'scores') {
        matchData.scoreA = result.scores[0]
        matchData.scoreB = result.scores[1]
      }
    } else {
      matchData.winnerId = winnerIds.length > 0 ? winnerIds[0] : ''
      if (result.kind === 'scores') {
        matchData.scores = Object.fromEntries(
          players.map((p, i) => [p.id, result.scores[i] ?? 0]),
        )
      }
    }
    tx.set(matchRef, matchData)

    return { deltas, winnerIds }
  })

  // ---- FASE 2: update dei giocatori ----
  // La partita è già committata, quindi le regole possono verificare il
  // puntatore `last_match_id`. Si ri-legge ogni giocatore dentro la transazione
  // e si applica il delta allo stato più recente (niente lost update).
  const today = new Date().toISOString().slice(0, 10)
  const wins = new Set(winnerIds)
  await runTransaction(db, async (tx) => {
    const playerRefs = playerIds.map((id) => doc(db, 'players', id))
    const snaps = await Promise.all(playerRefs.map((r) => tx.get(r)))

    for (let i = 0; i < playerIds.length; i++) {
      const snap = snaps[i]
      if (!snap.exists()) throw new Error('Giocatore non trovato nel database')
      const p = { ...(snap.data() as Omit<Player, 'id'>), id: playerIds[i] } as Player
      const delta = deltas[p.id]

      const details = {
        ...((p.sport_details as Record<string, SportStats> | undefined)?.[key] ?? {}),
      }
      const newPunteggio =
        sportElo(p.sport_details as Record<string, SportStats> | undefined, key) + delta
      const newDetails: SportStats = {
        ...details,
        punteggio: newPunteggio,
        games_played: (details.games_played ?? 0) + 1,
        wins: (details.wins ?? 0) + (wins.has(p.id) ? 1 : 0),
        elo_history: { ...(details.elo_history ?? {}), [today]: newPunteggio },
        last_stats_refresh: serverTimestamp(),
      }
      const sportDetails = {
        ...((p.sport_details as Record<string, SportStats> | undefined) ?? {}),
        [key]: newDetails,
      }
      // ELO generale = media degli ELO di tutti i sport giocati.
      const ratings = Object.values(sportDetails)
        .map((sd) => sd.punteggio)
        .filter((n): n is number => typeof n === 'number')
      const general =
        ratings.length > 0
          ? Math.round(ratings.reduce((a, b) => a + b, 0) / ratings.length)
          : (p.general_elo ?? 500)

      // `last_match_id`: puntatore obbligatorio per le regole Firestore —
      // l'update ELO è valido solo se riferisce una partita di cui il
      // creator (chi registra) è autore e il giocatore è partecipante.
      tx.update(doc(db, 'players', p.id), {
        sport_details: sportDetails,
        general_elo: general,
        total_games_played: (p.total_games_played ?? 0) + 1,
        last_match_id: matchRef.id,
      })
    }
  })

  // ---- liquidazione scommesse (sostituisce il trigger onMatchCreated) ----
  // La Netlify Function scansiona le scommesse `pending` dello sport e le
  // liquidata sulle partite già committate (idempotente). Best-effort: un
  // errore qui NON deve fallire la registrazione della partita — il backlog
  // viene recuperato dalla prossima partita o da un invoke manuale.
  callFn('settle-bets', {}).catch((err) => {
    console.error('settle-bets fallita (il backlog resterà pendente)', err)
  })

  return { matchId: matchRef.id, eloChanges: deltas }
}

/** Vista di una partita per la UI (timestamp già convertito in Date). */
export interface MatchView {
  id: string
  sport: string
  type: 'oneVsOne' | 'ffa'
  players: string[]
  eloChanges: Record<string, number>
  winnerIds: string[]
  losers: string[]
  final_score: string
  date: Date | null
  createdBy: string
  scores?: Record<string, number>
  scoreA?: number
  scoreB?: number
  team1?: string[]
  team2?: string[]
  winnerId?: string
}

/** Tutte le partite, dalla più recente alla più vecchia. */
export async function fetchMatches(): Promise<MatchView[]> {
  const snap = await getDocs(
    query(collection(db, 'matches'), orderBy('date', 'desc')),
  )
  return snap.docs.map((d) => {
    const data = d.data() as Record<string, unknown>
    const ts = data.date as { toDate?: () => Date } | null
    // I match vecchi non hanno `type`: si deduce dai campi presenti.
    const type = (data.type as MatchView['type']) ??
      (Array.isArray(data.team1) ? 'oneVsOne' : 'ffa')
    return {
      id: d.id,
      sport: (data.sport as string) ?? '',
      type,
      players: (data.players as string[]) ?? [],
      eloChanges: (data.eloChanges as Record<string, number>) ?? {},
      winnerIds: (data.winnerIds as string[]) ?? [],
      losers: (data.losers as string[]) ?? [],
      final_score: (data.final_score as string) ?? '',
      date: ts?.toDate?.() ?? null,
      createdBy: (data.createdBy as string) ?? '',
      scores: data.scores as Record<string, number> | undefined,
      scoreA: data.scoreA as number | undefined,
      scoreB: data.scoreB as number | undefined,
      team1: data.team1 as string[] | undefined,
      team2: data.team2 as string[] | undefined,
      winnerId: data.winnerId as string | undefined,
    }
  })
}

/** Carica i nomi dei partecipanti per la UI (uid → "Nome C."). */
export async function fetchPlayerNames(uids: string[]): Promise<Record<string, string>> {
  const unique = [...new Set(uids)]
  const entries = await Promise.all(
    unique.map(async (id) => {
      const snap = await getDoc(doc(db, 'players', id))
      const p = snap.data() as Omit<Player, 'id'> | undefined
      return [id, p ? shortName({ ...(p as Player), id }) : id.slice(0, 6)] as const
    }),
  )
  return Object.fromEntries(entries)
}
