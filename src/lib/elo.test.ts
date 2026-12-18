import { describe, expect, it } from 'vitest'
import {
  DEFAULT_ELO,
  expectedScore,
  ffaPairwiseDeltas,
  oneVsOneDelta,
  outcomeFromScores,
  outcomeFromWinner,
  sportElo,
  type FfaEntry,
} from './elo'

describe('expectedScore', () => {
  it('parità = 0.5', () => {
    expect(expectedScore(500, 500)).toBeCloseTo(0.5)
  })

  it('200 punti di vantaggio ≈ 0.76', () => {
    expect(expectedScore(700, 500)).toBeCloseTo(1 / (1 + Math.pow(10, -0.5)))
    expect(expectedScore(700, 500)).toBeGreaterThan(0.75)
    expect(expectedScore(700, 500)).toBeLessThan(0.77)
  })

  it('è simmetrico', () => {
    expect(expectedScore(800, 600) + expectedScore(600, 800)).toBeCloseTo(1)
  })
})

describe('oneVsOneDelta', () => {
  it('alla pari: vittoria = +16, sconfitta = -16, pareggio = 0', () => {
    expect(oneVsOneDelta(500, 500, 1)).toBe(16)
    expect(oneVsOneDelta(500, 500, 0)).toBe(-16)
    expect(oneVsOneDelta(500, 500, 0.5)).toBe(0)
  })

  it('lo sfavorito che vince guadagna più di quanto perderebbe il favorito', () => {
    const underdogWin = oneVsOneDelta(500, 700, 1)
    const favoriteWin = oneVsOneDelta(700, 500, 1)
    expect(underdogWin).toBeGreaterThan(favoriteWin)
    expect(underdogWin).toBeGreaterThan(16)
    expect(favoriteWin).toBeLessThan(16)
  })

  it('è zero-sum (B perde esattamente quello che A guadagna)', () => {
    // deltaB = -deltaA per costruzione: verifico la formula simmetrica
    const d = oneVsOneDelta(650, 520, 1)
    expect(oneVsOneDelta(520, 650, 0)).toBe(-d)
  })
})

describe('ffaPairwiseDeltas', () => {
  const fourEqual: FfaEntry[] = [1, 2, 3, 4].map((n) => ({ id: `p${n}`, elo: 500 }))

  it('4 giocatori alla pari, un solo vincitore: +5 per coppia = +15', () => {
    // K_pair = 32/3 ≈ 10.67; delta per coppia alla pari = round(10.67 × 0.5) = 5
    const deltas = ffaPairwiseDeltas(fourEqual, outcomeFromWinner('p1'))
    expect(deltas.p1).toBe(15)
    expect(deltas.p2).toBe(-5)
    expect(deltas.p3).toBe(-5)
    expect(deltas.p4).toBe(-5)
  })

  it('somma sempre 0 (zero-sum)', () => {
    const entries: FfaEntry[] = [
      { id: 'a', elo: 700, score: 5 },
      { id: 'b', elo: 520, score: 3 },
      { id: 'c', elo: 480, score: 3 },
      { id: 'd', elo: 610, score: 0 },
    ]
    const deltas = ffaPairwiseDeltas(entries, outcomeFromScores)
    const sum = Object.values(deltas).reduce((x, y) => x + y, 0)
    expect(sum).toBe(0)
  })

  it('tutti alla pari con tutti alla pari → 0 (solo pareggi)', () => {
    const entries: FfaEntry[] = [
      { id: 'a', elo: 500, score: 2 },
      { id: 'b', elo: 500, score: 2 },
    ]
    const deltas = ffaPairwiseDeltas(entries, outcomeFromScores)
    expect(deltas.a).toBe(0)
    expect(deltas.b).toBe(0)
  })

  it('K_pair = K/(n-1): con 2 giocatori equivale al 1v1', () => {
    const entries: FfaEntry[] = [
      { id: 'a', elo: 500 },
      { id: 'b', elo: 500 },
    ]
    const deltas = ffaPairwiseDeltas(entries, outcomeFromWinner('a'))
    expect(deltas.a).toBe(16)
    expect(deltas.b).toBe(-16)
  })

  it('il più forte che batte tutti guadagna meno del più debole (somma 0)', () => {
    const entries: FfaEntry[] = [
      { id: 'strong', elo: 900 },
      { id: 'mid', elo: 500 },
      { id: 'weak', elo: 300 },
    ]
    const deltas = ffaPairwiseDeltas(entries, outcomeFromWinner('weak'))
    expect(deltas.weak).toBeGreaterThan(0)
    expect(deltas.strong).toBeLessThan(0)
    expect(Object.values(deltas).reduce((x, y) => x + y, 0)).toBe(0)
  })

  it('lancia con meno di 2 giocatori', () => {
    expect(() => ffaPairwiseDeltas([{ id: 'solo', elo: 500 }], () => 0.5)).toThrow()
  })
})

describe('outcomeFromScores', () => {
  it('più punti vince, pari = 0.5', () => {
    const a = { id: 'a', elo: 500, score: 3 }
    const b = { id: 'b', elo: 500, score: 1 }
    const c = { id: 'c', elo: 500, score: 1 }
    expect(outcomeFromScores(a, b)).toBe(1)
    expect(outcomeFromScores(b, a)).toBe(0)
    expect(outcomeFromScores(b, c)).toBe(0.5)
  })
})

describe('sportElo', () => {
  it('default 500 se lo sport non esiste', () => {
    expect(sportElo(undefined, 'briscola')).toBe(DEFAULT_ELO)
    expect(sportElo({}, 'briscola')).toBe(500)
  })

  it('legge punteggio esistente', () => {
    const sd = { scopone: { punteggio: 1027 } }
    expect(sportElo(sd, 'scopone')).toBe(1027)
  })
})
