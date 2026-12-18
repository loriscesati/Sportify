/**
 * Calcolo puro degli ELO delta di una partita, a partire da:
 * - i partecipanti con il loro ELO *di quel sport*
 * - la configurazione dello sport (1v1 / free-for-all, tipo punteggio)
 * - il risultato inserito (punteggi oppure vincitore scelto)
 *
 * Nessuna dipendenza da Firebase: testabile e riusabile.
 */
import {
  ffaPairwiseDeltas,
  oneVsOneDelta,
  outcomeFromScores,
  outcomeFromWinner,
  type FfaEntry,
} from './elo'
import type { EloType, ScoreType } from './types'

/** Risultato di partita in forma normalizzata. */
export type MatchResult =
  /** Punteggi per partecipante, allineati a `entries` (1v1: [A, B]). */
  | { kind: 'scores'; scores: number[] }
  /** Indice del vincitore tra i partecipanti (giochi a vincitore unico). */
  | { kind: 'winner'; winnerIndex: number }

/**
 * Outcome pairwise per un FFA "countdown" (es. freccette):
 * vince chi ha punteggio più BASSO.
 */
function outcomeFromScoresLowWins(a: FfaEntry, b: FfaEntry): number {
  const sa = a.score ?? 0
  const sb = b.score ?? 0
  if (sa < sb) return 1
  if (sa > sb) return 0
  return 0.5
}

/**
 * Delta ELO per ogni partecipante `{ playerId: delta }`.
 * La somma è sempre 0 (zero-sum, pair per pair).
 * Lancia se il risultato è incoerente con i partecipanti.
 */
export function computeEloChanges(
  entries: FfaEntry[],
  eloType: EloType,
  scoreType: ScoreType,
  result: MatchResult,
): Record<string, number> {
  const countdown = scoreType === 'countdown'

  if (eloType === 'oneVsOne') {
    if (entries.length !== 2) throw new Error('Uno contro uno richiede 2 giocatori')
    const [a, b] = entries

    if (result.kind === 'winner') {
      const w = entries[result.winnerIndex]
      const l = entries[1 - result.winnerIndex]
      const delta = oneVsOneDelta(w.elo, l.elo, 1)
      return { [w.id]: delta, [l.id]: -delta }
    }

    const [sA, sB] = result.scores
    const aWins = countdown ? sA < sB : sA > sB
    const draw = sA === sB
    const s = draw ? 0.5 : aWins ? 1 : 0
    const deltaA = oneVsOneDelta(a.elo, b.elo, s)
    return { [a.id]: deltaA, [b.id]: -deltaA }
  }

  // Free-for-all
  if (entries.length < 2) throw new Error('Servono almeno 2 giocatori')
  if (scoreType === 'winnerTakesAll') {
    if (result.kind !== 'winner') {
      throw new Error('Vincitore unico: seleziona il vincitore')
    }
    const winner = entries[result.winnerIndex]
    return ffaPairwiseDeltas(entries, outcomeFromWinner(winner.id))
  }

  if (result.kind !== 'scores') {
    throw new Error('Risultato a punteggi mancante')
  }
  const withScores = entries.map((e, i) => ({ ...e, score: result.scores[i] ?? 0 }))
  const outcome = countdown ? outcomeFromScoresLowWins : outcomeFromScores
  return ffaPairwiseDeltas(withScores, outcome)
}

/**
 * Indici dei partecipanti con il punteggio massimo (vincenti):
 * per lo countdown vincono i punteggi più bassi. Rilevante solo
 * per i FFA a punteggi (il 1v1 ha già il suo vincitore).
 */
export function topScoreIndices(
  scores: number[],
  countdown: boolean,
): number[] {
  const best = countdown ? Math.min(...scores) : Math.max(...scores)
  return scores.reduce<number[]>((acc, s, i) => (s === best ? [...acc, i] : acc), [])
}
