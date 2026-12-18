/**
 * Logica ELO di Sportify — formule compatibili con la vecchia app
 * (K=32, base 400, ELO di default 500) con free-for-all "pairwise".
 *
 * Free-for-all: ogni coppia di giocatori disputa un mini-incontro contro
 * tutte le altre. K_pair = K/(n-1) così che il totale mosso resti ~K.
 * Stesso punteggio = pareggio (S = 0.5). Ogni pair è zero-sum, quindi
 * la somma dei delta di tutti i giocatori è sempre 0 (arrotondati per pair).
 */

export const K_FACTOR = 32
export const DEFAULT_ELO = 500

/** Probabilità attesa che A batta B. */
export function expectedScore(eloA: number, eloB: number): number {
  return 1 / (1 + Math.pow(10, (eloB - eloA) / 400))
}

/**
 * Delta ELO 1v1 per il giocatore A.
 * @param sA esito per A: 1 vittoria, 0.5 pareggio, 0 sconfitta.
 * Il delta di B è esattamente -deltaA (zero-sum).
 */
export function oneVsOneDelta(eloA: number, eloB: number, sA: number): number {
  return Math.round(K_FACTOR * (sA - expectedScore(eloA, eloB)))
}

export interface FfaEntry {
  id: string
  elo: number
  /** Punteggio nel match (per il confronto pairwise). */
  score?: number
}

/**
 * Delta ELO pairwise per un free-for-all.
 * Restituisce { playerId: delta } con somma esattamente 0.
 *
 * L'esito di ogni coppia è determinato da:
 * - `outcome(i, j)`: 1 se i batte j, 0.5 pareggio, 0 se j batte i.
 */
export function ffaPairwiseDeltas(
  entries: FfaEntry[],
  outcome: (i: FfaEntry, j: FfaEntry) => number,
): Record<string, number> {
  if (entries.length < 2) throw new Error('Servono almeno 2 giocatori')
  const kPair = K_FACTOR / (entries.length - 1)
  const deltas: Record<string, number> = Object.fromEntries(
    entries.map((e) => [e.id, 0]),
  )

  for (let i = 0; i < entries.length; i++) {
    for (let j = i + 1; j < entries.length; j++) {
      const a = entries[i]
      const b = entries[j]
      const sA = outcome(a, b)
      const delta = Math.round(kPair * (sA - expectedScore(a.elo, b.elo)))
      deltas[a.id] += delta
      deltas[b.id] -= delta // zero-sum garantito pair per pair
    }
  }
  return deltas
}

/** Outcome da punteggi: più punti vince, pari = pareggio. */
export function outcomeFromScores(a: FfaEntry, b: FfaEntry): number {
  if ((a.score ?? 0) > (b.score ?? 0)) return 1
  if ((a.score ?? 0) < (b.score ?? 0)) return 0
  return 0.5
}

/** Outcome da vincitore unico: il vincitore batte tutti, gli altri perdono. */
export function outcomeFromWinner(winnerId: string) {
  return (a: FfaEntry, b: FfaEntry): number => {
    if (a.id === winnerId) return 1
    if (b.id === winnerId) return 0
    return 0.5 // i due perdenti sono considerati a pari merito
  }
}

/** ELO corrente di un giocatore per uno sport (default 500 come la vecchia app). */
export function sportElo(
  sportDetails: Record<string, unknown> | undefined,
  sportKey: string,
): number {
  const sd = sportDetails?.[sportKey] as { punteggio?: number } | undefined
  return sd?.punteggio ?? DEFAULT_ELO
}
