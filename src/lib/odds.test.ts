import { describe, expect, it } from 'vitest'
import {
  computeOdds,
  DEFAULT_ODDS_CONFIG,
  historicalDominance,
  normalizeOddsConfig,
  oneVsOneOdds,
  teamOdds,
  type OddsConfig,
  type OddsMatch,
  type OddsPlayer,
} from './odds'

const NOW = Date.UTC(2026, 0, 15)
const DAY = 86_400_000
const daysAgo = (d: number) => NOW - d * DAY

const player = (id: string, elo?: number): OddsPlayer => ({
  id,
  sport_details: elo === undefined ? undefined : { tennis: { punteggio: elo } },
})

const h2h = (p1: string, p2: string, winnerId: string, days: number, over: Partial<OddsMatch> = {}): OddsMatch => ({
  sport: 'tennis',
  type: 'oneVsOne',
  team1: [p1],
  team2: [p2],
  winnerId,
  dateMs: daysAgo(days),
  ...over,
})

const cfg: OddsConfig = { houseEdgePercentage: 0.1, historicalEloAdjustment: 50, recencyDecayFactor: 0.05 }

describe('normalizeOddsConfig', () => {
  it('null/undefined/garbage → null', () => {
    expect(normalizeOddsConfig(null)).toBeNull()
    expect(normalizeOddsConfig(undefined)).toBeNull()
    expect(normalizeOddsConfig('x')).toBeNull()
  })
  it('campi mancanti → default', () => {
    expect(normalizeOddsConfig({})).toEqual(DEFAULT_ODDS_CONFIG)
  })
  it('passa i valori validi', () => {
    expect(
      normalizeOddsConfig({ houseEdgePercentage: 0.1, historicalEloAdjustment: 40, recencyDecayFactor: 0.02 }),
    ).toEqual({ houseEdgePercentage: 0.1, historicalEloAdjustment: 40, recencyDecayFactor: 0.02 })
  })
})

describe('historicalDominance', () => {
  it('conta solo 1v1 dello sport tra i due giocatori', () => {
    const matches: OddsMatch[] = [
      h2h('a', 'b', 'Team1', 0), // rilevante
      { ...h2h('a', 'b', 'Team1', 0), sport: 'briscola' }, // altro sport
      { ...h2h('a', 'b', 'Team1', 0), type: 'ffa' }, // ffa
      { ...h2h('a', 'b', 'Team1', 0), team1: ['a', 'c'] }, // non 1v1
      h2h('a', 'c', 'Team1', 0), // terzo giocatore
    ]
    const r = historicalDominance('a', 'b', matches, 'tennis', NOW, 0.05)
    expect(r.count).toBe(1)
    expect(r.dominance).toBe(1)
  })
  it('le 1v1 legacy senza type contano; i pareggi no (FIX winnerId)', () => {
    const legacy: OddsMatch = { sport: 'tennis', team1: ['a'], team2: ['b'], winnerId: 'Team1', dateMs: daysAgo(1) }
    const r = historicalDominance('a', 'b', [legacy], 'tennis', NOW, 0.05)
    expect(r.count).toBe(1)
    expect(r.dominance).toBe(1) // con il vecchio bug (`winner`) sarebbe stato 0
  })
  it('orientamento invertito e winnerId="" gestiti', () => {
    const swapped = h2h('b', 'a', 'Team2', 0) // 'a' è in team2, vince 'Team2' → vince 'a'
    const r1 = historicalDominance('a', 'b', [swapped], 'tennis', NOW, 0.05)
    expect(r1.dominance).toBe(1)
    const draw = h2h('a', 'b', '', 0)
    const r2 = historicalDominance('a', 'b', [draw], 'tennis', NOW, 0.05)
    expect(r2.count).toBe(1)
    expect(r2.dominance).toBe(0)
  })
  it('peso esponenziale sulla recenza', () => {
    const matches = [h2h('a', 'b', 'Team1', 0), h2h('a', 'b', 'Team2', 20)]
    const r = historicalDominance('a', 'b', matches, 'tennis', NOW, 0.05)
    const expected = (1 - Math.exp(-1)) / (1 + Math.exp(-1))
    expect(r.dominance).toBeCloseTo(expected, 6)
    expect(r.dominance).toBeGreaterThan(0)
  })
})

describe('oneVsOneOdds', () => {
  const fiveP1Wins = Array.from({ length: 5 }, () => h2h('a', 'b', 'Team1', 0))

  it('config null → non disponibili', () => {
    const r = oneVsOneOdds(player('a'), player('b'), 'tennis', [], null, NOW)
    expect(r).toMatchObject({ team1: 0, team2: 0, available: false })
  })
  it('< 5 scontri diretti → non disponibili', () => {
    const r = oneVsOneOdds(player('a'), player('b'), 'tennis', fiveP1Wins.slice(0, 4), cfg, NOW)
    expect(r.available).toBe(false)
    expect(r.reason).toContain('5')
  })
  it('5 partite, tutte vinte da A, elo 600 vs 500 → 1.18 / 3.75', () => {
    // eff: 600+50=650 vs 500-50=450 → p1 = 1/(1+10^-0.5) ≈ 0.75975
    // odds1 = (1/p1)·0.9 ≈ 1.1846 → 1.18 ; odds2 = (1/(1-p1))·0.9 ≈ 3.7460 → 3.75
    const r = oneVsOneOdds(player('a', 600), player('b', 500), 'tennis', fiveP1Wins, cfg, NOW)
    expect(r).toEqual({ team1: 1.18, team2: 3.75, available: true })
  })
  it('house edge riduce le quote', () => {
    const noEdge = { ...cfg, houseEdgePercentage: 0 }
    const withEdge = oneVsOneOdds(player('a', 600), player('b', 500), 'tennis', fiveP1Wins, cfg, NOW)
    const without = oneVsOneOdds(player('a', 600), player('b', 500), 'tennis', fiveP1Wins, noEdge, NOW)
    expect(withEdge.team1).toBeLessThan(without.team1)
    expect(withEdge.team2).toBeLessThan(without.team2)
  })
  it('clamp minimo 1.01 con divario enorme', () => {
    const r = oneVsOneOdds(player('a', 5000), player('b', 500), 'tennis', fiveP1Wins, cfg, NOW)
    expect(r.team1).toBe(1.01)
    expect(r.available).toBe(true)
  })
})

describe('teamOdds', () => {
  it('squadre uguali → 1.90 con edge di default 0.05', () => {
    const r = teamOdds([player('a', 500)], [player('b', 500)], 'tennis', null)
    expect(r).toEqual({ team1: 1.9, team2: 1.9, available: true })
  })
  it('usa la media ELO dei membri', () => {
    const r = teamOdds([player('a', 600), player('b', 400)], [player('c', 500)], 'tennis', null)
    expect(r.team1).toBe(1.9)
  })
  it('clamp [1.10, 5.00]', () => {
    const r = teamOdds([player('a', 4000)], [player('b', 500)], 'tennis', { ...DEFAULT_ODDS_CONFIG })
    expect(r.team1).toBe(1.1)
    expect(r.team2).toBe(5)
  })
  it('squadra vuota → non disponibile', () => {
    expect(teamOdds([], [player('a')], 'tennis', null).available).toBe(false)
  })
})

describe('computeOdds', () => {
  it('1v1 → percorso H2H (storico insufficiente blocca)', () => {
    const r = computeOdds({
      sport: 'tennis',
      team1: [player('a')],
      team2: [player('b')],
      matches: [],
      config: cfg,
      nowMs: NOW,
    })
    expect(r.available).toBe(false)
  })
  it('2v2 → percorso squadre (sempre disponibile)', () => {
    const r = computeOdds({
      sport: 'tennis',
      team1: [player('a'), player('b')],
      team2: [player('c'), player('d')],
      matches: [],
      config: cfg,
      nowMs: NOW,
    })
    expect(r.available).toBe(true)
    expect(r.team1).toBeGreaterThanOrEqual(1.1)
    expect(r.team2).toBeLessThanOrEqual(5)
  })
})
