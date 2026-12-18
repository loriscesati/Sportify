/**
 * Quote di scommessa — porting TS di `betting_odds.dart` (1v1 con storico H2H)
 * e del calcolo a squadre di `betting_page.dart`, con correzioni:
 *
 * 1. Il vincitore si legge da `winnerId` ('Team1' | 'Team2' | ''), non da
 *    `winner`: la vecchia app leggeva un campo mai scritto, quindi dominanza
 *    storica e settlement non functionalizzavano mai in produzione.
 * 2. Le partite 1v1 "vecchie" non hanno il campo `type`: sono rilevanti se
 *    `type` manca o vale 'oneVsOne' (il vecchio filtro `type == 'singolo'`
 *    non corrispondeva a nessun documento live).
 * 3. Fallback house edge per campo mancante: 0.05 (la vecchia app aveva
 *    `?? 0.50` nel percorso 1v1 — probabile typo; il doc live ha 0.1).
 *
 * I pareggi (`winnerId === ''`) contano nello storico ma non attribuiscono
 * vittorie. Le partite con data non valida vengono ignorate.
 *
 * Modulo puro: nessuna dipendenza da Firebase. Il chiamante converte i
 * Timestamp Firestore in epoch-ms (`dateMs`) e carica la config da
 * `banco/stats` (o passa `null` se il documento manca/è illeggibile).
 */

import { expectedScore, sportElo } from './elo.js'

export interface OddsConfig {
  /** Margine della casa: le quote vengono moltiplicate per (1 - edge). */
  houseEdgePercentage: number
  /** Ajustment ELO applicato al fattore di dominanza storico. */
  historicalEloAdjustment: number
  /** Decadimento esponenziale dei pesi: exp(-decay · giorni). */
  recencyDecayFactor: number
}

export const DEFAULT_ODDS_CONFIG: OddsConfig = {
  houseEdgePercentage: 0.05,
  historicalEloAdjustment: 50,
  recencyDecayFactor: 0.05,
}

/** Sotto questa soglia di scontri diretti 1v1 le quote non sono disponibili. */
export const MIN_H2H_MATCHES = 5
/** Clamp quote 1v1 (sotto questo valore → minimo). */
export const H2H_ODDS_MIN = 1.01
/** Clamp quote a squadre (come la vecchia app). */
export const TEAM_ODDS_MIN = 1.1
export const TEAM_ODDS_MAX = 5.0

const DAY_MS = 86_400_000

export interface OddsPlayer {
  id: string
  sport_details?: Record<string, unknown>
}

/** Vista minimale di un match Firestore necessaria alle quote. */
export interface OddsMatch {
  sport?: string
  type?: string
  team1?: string[]
  team2?: string[]
  winnerId?: string
  /** Epoch-ms (il chiamante converte il Timestamp Firestore). */
  dateMs?: number
}

export interface OddsResult {
  team1: number
  team2: number
  /** false → quote 0: scommesse non consentite (come `odds == 0.0` nella vecchia app). */
  available: boolean
  reason?: string
}

/** Arrotonda a 2 decimali (come `toStringAsFixed(2)` + parse nella vecchia app). */
function round2(x: number): number {
  return Math.round(x * 100) / 100
}

/**
 * Fattor di dominanza storico tra due giocatori in uno sport:
 * solo scontri diretti 1v1 (in qualsiasi orientamento), peso
 * exp(-decay · giorni). Restituisce anche il numero di partite rilevanti.
 */
export function historicalDominance(
  player1Id: string,
  player2Id: string,
  matches: OddsMatch[],
  sport: string,
  nowMs: number,
  decayFactor: number,
): { dominance: number; count: number } {
  let w1 = 0
  let w2 = 0
  let totalWeight = 0
  let count = 0

  for (const m of matches) {
    if (m.sport !== sport) continue
    // FIX: le 1v1 legacy non hanno `type`; 'ffa' (e tipi ignoti) esclusi.
    if (m.type !== undefined && m.type !== 'oneVsOne') continue
    if (!Array.isArray(m.team1) || !Array.isArray(m.team2)) continue
    if (m.team1.length !== 1 || m.team2.length !== 1) continue
    const [a, b] = [m.team1[0], m.team2[0]]
    const p1InT1 = a === player1Id && b === player2Id
    const p1InT2 = a === player2Id && b === player1Id
    if (!p1InT1 && !p1InT2) continue
    if (typeof m.dateMs !== 'number' || !Number.isFinite(m.dateMs)) continue

    count++
    const days = Math.max(0, Math.floor((nowMs - m.dateMs) / DAY_MS))
    const weight = Math.exp(-decayFactor * days)
    totalWeight += weight

    // FIX: la vecchia app leggeva `match.winner` (campo mai scritto).
    const winner = m.winnerId
    if (p1InT1) {
      if (winner === 'Team1') w1 += weight
      else if (winner === 'Team2') w2 += weight
    } else {
      if (winner === 'Team1') w2 += weight
      else if (winner === 'Team2') w1 += weight
    }
  }

  if (totalWeight === 0) return { dominance: 0, count }
  return { dominance: (w1 - w2) / totalWeight, count }
}
/**
 * Quote 1v1 basate su ELO corrente + dominanza storica H2H.
 * `config === null` (doc `banco/stats` mancante/illeggibile) → non disponibili,
 * come nella vecchia app (`_hasLoadedConfigSuccessfully === false`).
 */
export function oneVsOneOdds(
  player1: OddsPlayer,
  player2: OddsPlayer,
  sport: string,
  matches: OddsMatch[],
  config: OddsConfig | null,
  nowMs: number = Date.now(),
): OddsResult {
  if (!config) {
    return { team1: 0, team2: 0, available: false, reason: 'Configurazione quote non disponibile' }
  }
  const elo1 = sportElo(player1.sport_details, sport)
  const elo2 = sportElo(player2.sport_details, sport)
  const { dominance, count } = historicalDominance(
    player1.id,
    player2.id,
    matches,
    sport,
    nowMs,
    config.recencyDecayFactor,
  )
  if (count < MIN_H2H_MATCHES) {
    return {
      team1: 0,
      team2: 0,
      available: false,
      reason: `Servono almeno ${MIN_H2H_MATCHES} scontri diretti in ${sport} (ora ce ne sono ${count})`,
    }
  }

  const adj = dominance * config.historicalEloAdjustment
  const eff1 = Math.round(elo1 + adj)
  const eff2 = Math.round(elo2 - adj)
  const p1 = expectedScore(eff1, eff2)
  const odds1 = Math.max(H2H_ODDS_MIN, (1 / p1) * (1 - config.houseEdgePercentage))
  const odds2 = Math.max(H2H_ODDS_MIN, (1 / (1 - p1)) * (1 - config.houseEdgePercentage))
  return { team1: round2(odds1), team2: round2(odds2), available: true }
}

/**
 * Quote a squadre (3+ giocatori):-media ELO di squadra, probabilità
 * proporzionale alla skill, clamp [1.10, 5.00]. Funziona anche senza config
 * (house edge di default 0.05), come il percorso team della vecchia app.
 */
export function teamOdds(
  team1: OddsPlayer[],
  team2: OddsPlayer[],
  sport: string,
  config: OddsConfig | null,
): OddsResult {
  if (team1.length === 0 || team2.length === 0) {
    return { team1: 0, team2: 0, available: false, reason: 'Squadre vuote' }
  }
  const avg = (team: OddsPlayer[]) =>
    team.reduce((s, p) => s + sportElo(p.sport_details, sport), 0) / team.length
  const s1 = Math.max(1, avg(team1))
  const s2 = Math.max(1, avg(team2))
  const total = s1 + s2
  const houseEdge = config?.houseEdgePercentage ?? DEFAULT_ODDS_CONFIG.houseEdgePercentage
  const o1 = (1 / (s1 / total)) * (1 - houseEdge)
  const o2 = (1 / (s2 / total)) * (1 - houseEdge)
  const clamp = (x: number) => Math.min(TEAM_ODDS_MAX, Math.max(TEAM_ODDS_MIN, x))
  return { team1: round2(clamp(o1)), team2: round2(clamp(o2)), available: true }
}

/**
 * Entry point unico: 1v1 (1 contro 1) → percorso H2H; altrimenti squadre.
 * `sport` è la chiave minuscola (vedi `sportKey`).
 */
export function computeOdds(input: {
  sport: string
  team1: OddsPlayer[]
  team2: OddsPlayer[]
  matches: OddsMatch[]
  config: OddsConfig | null
  nowMs?: number
}): OddsResult {
  if (input.team1.length === 1 && input.team2.length === 1) {
    return oneVsOneOdds(input.team1[0], input.team2[0], input.sport, input.matches, input.config, input.nowMs)
  }
  return teamOdds(input.team1, input.team2, input.sport, input.config)
}

/**
 * Normalizza i dati grezzi del doc `banco/stats` in una config usabile.
 * `null` se il documento manca o non è un oggetto (→ 1v1 non scommettibile).
 */
export function normalizeOddsConfig(data: unknown): OddsConfig | null {
  if (typeof data !== 'object' || data === null) return null
  const d = data as Record<string, unknown>
  const num = (v: unknown, dflt: number): number =>
    typeof v === 'number' && Number.isFinite(v) ? v : dflt
  return {
    houseEdgePercentage: num(d.houseEdgePercentage, DEFAULT_ODDS_CONFIG.houseEdgePercentage),
    historicalEloAdjustment: num(d.historicalEloAdjustment, DEFAULT_ODDS_CONFIG.historicalEloAdjustment),
    recencyDecayFactor: num(d.recencyDecayFactor, DEFAULT_ODDS_CONFIG.recencyDecayFactor),
  }
}
