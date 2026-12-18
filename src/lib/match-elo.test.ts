import { describe, expect, it } from 'vitest'
import { computeEloChanges, topScoreIndices } from './match-elo'

const equal = (n: number) =>
  Array.from({ length: n }, (_, i) => ({ id: `p${i}`, elo: 500 }))

describe('computeEloChanges — oneVsOne', () => {
  it('alla pari con punteggi: +16 / -16', () => {
    const d = computeEloChanges(equal(2), 'oneVsOne', 'simple', {
      kind: 'scores',
      scores: [3, 1],
    })
    expect(d.p0).toBe(16)
    expect(d.p1).toBe(-16)
  })

  it('il perdente è zero-sum del vincitore', () => {
    const d = computeEloChanges(
      [{ id: 'a', elo: 800 }, { id: 'b', elo: 400 }],
      'oneVsOne',
      'simple',
      { kind: 'scores', scores: [1, 5] },
    )
    expect(d.a + d.b).toBe(0)
    expect(d.a).toBeLessThan(0) // il favorito perde
    expect(d.b).toBeGreaterThan(0) // lo sfavorito vince
  })

  it('pareggio: delta opposti e simmetrici', () => {
    const d = computeEloChanges(
      [{ id: 'a', elo: 600 }, { id: 'b', elo: 500 }],
      'oneVsOne',
      'simple',
      { kind: 'scores', scores: [2, 2] },
    )
    expect(d.a + d.b).toBe(0)
    expect(d.a).toBe(-d.b)
    expect(d.a).toBeLessThan(0) // il più forte pareggiando "perde" atteso
  })

  it('countdown: vince chi ha meno punti', () => {
    const d = computeEloChanges(equal(2), 'oneVsOne', 'countdown', {
      kind: 'scores',
      scores: [10, 30],
    })
    expect(d.p0).toBe(16) // 10 < 30 → vince p0
    expect(d.p1).toBe(-16)
  })

  it('modo "vincitore unico" come i punteggi', () => {
    const d = computeEloChanges(equal(2), 'oneVsOne', 'winnerTakesAll', {
      kind: 'winner',
      winnerIndex: 1,
    })
    expect(d.p1).toBe(16)
    expect(d.p0).toBe(-16)
  })

  it('lancia con 3 giocatori in 1v1', () => {
    expect(() =>
      computeEloChanges(equal(3), 'oneVsOne', 'simple', { kind: 'scores', scores: [1, 2, 3] }),
    ).toThrow()
  })
})

describe('computeEloChanges — freeForAll', () => {
  it('vincitore unico su 4 alla pari: +15 per il vincitore', () => {
    const d = computeEloChanges(equal(4), 'freeForAll', 'winnerTakesAll', {
      kind: 'winner',
      winnerIndex: 0,
    })
    expect(d.p0).toBe(15)
    expect(Object.values(d).reduce((a, b) => a + b, 0)).toBe(0)
  })

  it('a punteggi: zero-sum e chi fa più punti guadagna', () => {
    const entries = [
      { id: 'a', elo: 500 },
      { id: 'b', elo: 500 },
      { id: 'c', elo: 500 },
    ]
    const d = computeEloChanges(entries, 'freeForAll', 'simple', {
      kind: 'scores',
      scores: [10, 0, 5],
    })
    expect(Object.values(d).reduce((x, y) => x + y, 0)).toBe(0)
    expect(d.a).toBeGreaterThan(0)
    expect(d.b).toBeLessThan(0)
  })

  it('countdown FFA: vince chi ha meno', () => {
    const d = computeEloChanges(equal(3), 'freeForAll', 'countdown', {
      kind: 'scores',
      scores: [40, 10, 25],
    })
    expect(d.p1).toBeGreaterThan(0)
    expect(d.p0).toBeLessThan(0)
  })

  it('richiede i punteggi quando lo sport non è a vincitore unico', () => {
    expect(() =>
      computeEloChanges(equal(3), 'freeForAll', 'simple', { kind: 'winner', winnerIndex: 0 }),
    ).toThrow()
  })
})

describe('topScoreIndices', () => {
  it('massimo punteggio (o minimo in countdown)', () => {
    expect(topScoreIndices([1, 5, 5, 2], false)).toEqual([1, 2])
    expect(topScoreIndices([40, 10, 25], true)).toEqual([1])
  })
})
