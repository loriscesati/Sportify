import { useEffect, useMemo, useState } from 'react'
import { fetchMatches, fetchPlayerNames, type MatchView } from '../lib/matches'
import { fetchSports } from '../lib/sports'
import { dataErrorMessage } from '../lib/errors'

/**
 * Storico partite.
 * Filtri applicati client-side per evitare indici compositi Firestore:
 * il dataset è piccolo (poche decine di partite/giornate).
 */
export default function HistoryPage() {
  const [matches, setMatches] = useState<MatchView[] | null>(null)
  const [names, setNames] = useState<Record<string, string>>({})
  const [sports, setSports] = useState<Record<string, string>>({})
  const [error, setError] = useState('')
  const [sportFilter, setSportFilter] = useState('')

  useEffect(() => {
    Promise.all([fetchMatches(), fetchSports()])
      .then(async ([m, s]) => {
        setMatches(m)
        setSports(
          Object.fromEntries(s.map((x) => [x.name.trim().toLowerCase(), x.name])),
        )
        const uids = m.flatMap((x) => x.players)
        setNames(await fetchPlayerNames(uids))
      })
      .catch((e) => setError(dataErrorMessage(e)))
  }, [])

  const filtered = useMemo(() => {
    if (!matches) return []
    return sportFilter
      ? matches.filter((m) => m.sport === sportFilter)
      : matches
  }, [matches, sportFilter])

  function sportLabel(key: string): string {
    return sports[key] ?? key
  }

  function playerName(uid: string): string {
    return names[uid] ?? uid.slice(0, 6)
  }

  return (
    <main className="page">
      <h1>Storico</h1>
      {error && <p className="error">{error}</p>}

      {matches && (
        <label className="filter">
          Filtra per sport
          <select value={sportFilter} onChange={(e) => setSportFilter(e.target.value)}>
            <option value="">Tutti</option>
            {[...new Set(matches.map((m) => m.sport))].sort().map((s) => (
              <option key={s} value={s}>
                {sportLabel(s)}
              </option>
            ))}
          </select>
        </label>
      )}

      {!matches && <p className="muted">Caricamento…</p>}
      {matches?.length === 0 && <p className="muted">Nessuna partita registrata.</p>}

      <ul className="list">
        {filtered.map((m) => (
          <li key={m.id} className="list-row match-row">
            <div className="match-head">
              <span className="badge">{sportLabel(m.sport)}</span>
              <span className="muted small">
                {m.date
                  ? m.date.toLocaleDateString('it-IT', {
                      day: '2-digit',
                      month: '2-digit',
                      year: 'numeric',
                    })
                  : ''}
              </span>
            </div>
            <p className="match-players">
              {m.players.map(playerName).join(', ') || '—'}
            </p>
            <p className="match-score">{m.final_score}</p>
          </li>
        ))}
      </ul>
      {matches && filtered.length > 0 && (
        <p className="muted small">{filtered.length} partite</p>
      )}
    </main>
  )
}
