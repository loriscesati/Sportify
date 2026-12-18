/** Valori iniziali del profilo, allineati alle regole Firestore. */
export const INITIAL_LIRE = 1936 // 1 € = 1.936 Lire
export const DEFAULT_ELO = 500

export interface Player {
  id: string
  nome: string
  cognome: string
  mail: string
  lire: number
  general_elo: number
  total_games_played: number
  [key: string]: unknown
}

/** Statistiche per singolo sport dentro `players.sport_details.{sport}`. */
export interface SportStats {
  punteggio?: number
  games_played?: number
  wins?: number
  elo_history?: Record<string, number>
  [key: string]: unknown
}

export type EloType = 'oneVsOne' | 'freeForAll'
export type ScoreType = 'simple' | 'sets' | 'winnerTakesAll' | 'countdown'

/** Documento `sports/{id}` (schema compatibile con la vecchia app). */
export interface Sport {
  id: string
  name: string
  eloType: EloType
  scoreType: ScoreType
  iconName?: string
  eloConfig?: Record<string, unknown>
  [key: string]: unknown
}

/**
 * Chiave con cui lo sport è referenziato nei match e in `sport_details`:
 * il nome minuscolo (la vecchia app usava `name.toLowerCase()`).
 */
export function sportKey(name: string): string {
  return name.trim().toLowerCase()
}

export const ELO_TYPE_LABEL: Record<EloType, string> = {
  oneVsOne: '1 contro 1',
  freeForAll: 'Tutti contro tutti',
}

export const SCORE_TYPE_LABEL: Record<ScoreType, string> = {
  simple: 'Punti',
  sets: 'Set',
  winnerTakesAll: 'Vincitore unico',
  countdown: 'Countdown (vince chi ha meno)',
}

