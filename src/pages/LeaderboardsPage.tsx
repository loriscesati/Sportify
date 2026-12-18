import { useEffect, useMemo, useState } from 'react'
import { fetchAllPlayers } from '../lib/players'
import AnimatedNumber from '../components/AnimatedNumber'
import { fetchSports } from '../lib/sports'
import { dataErrorMessage } from '../lib/errors'
import { DEFAULT_ELO, sportKey, type Player, type Sport, type SportStats } from '../lib/types'

type Row = { player: Player; elo: number; games: number; wins: number }

/** Classifiche: ELO generale oppure per singolo sport. */
export default function LeaderboardsPage() {
  const [players, setPlayers] = useState<Player[] | null>(null)
  const [sports, setSports] = useState<Sport[]>([])
  const [sportKeyFilter, setSportKeyFilter] = useState('') // '' = generale
  const [error, setError] = useState('')

  useEffect(() => {
    Promise.all([fetchAllPlayers(), fetchSports()])
      .then(([p, s]) => {
        setPlayers(p)
        setSports(s)
      })
      .catch((e) => setError(dataErrorMessage(e)))
  }, [])

  const rows = useMemo<Row[]>(() => {
    if (!players) return []
    if (!sportKeyFilter) {
      return players
        .map((p) => ({
          player: p,
          elo: p.general_elo ?? DEFAULT_ELO,
          games: p.total_games_played ?? 0,
          wins: 0,
        }))
        .sort((a, b) => b.elo - a.elo)
    }
    return players
      .map((p) => {
        const sd = (p.sport_details as Record<string, SportStats> | undefined)?.[sportKeyFilter]
        return {
          player: p,
          elo: sd?.punteggio ?? DEFAULT_ELO,
          games: sd?.games_played ?? 0,
          wins: sd?.wins ?? 0,
        }
      })
      .filter((r) => r.games > 0) // classifica solo chi ha giocato lo sport
      .sort((a, b) => b.elo - a.elo)
  }, [players, sportKeyFilter])

  function displayName(p: Player): string {
    return `${p.nome} ${p.cognome}`
  }

  return (
    <main className="page">
      <h1>Classifiche</h1>
      {error && <p className="error">{error}</p>}

      <label className="filter">
        Classifica
        <select
          value={sportKeyFilter}
          onChange={(e) => setSportKeyFilter(e.target.value)}
        >
          <option value="">Generale (media ELO)</option>
          {sports.map((s) => (
            <option key={s.id} value={sportKey(s.name)}>
              {s.name}
            </option>
          ))}
        </select>
      </label>

      {!players && <p className="muted">Caricamento…</p>}
      {players && rows.length === 0 && (
        <p className="muted">Nessun risultato per questa classifica.</p>
      )}

      <ol className="list ranking">
        {rows.map((r, i) => (
          <li key={r.player.id} className="list-row ranking-row">
            <span className={`rank-pos rank-${i + 1}`}>{i + 1}º</span>
            <span className="list-title">{displayName(r.player)}</span>
            <span className="badges">
              {sportKeyFilter && (
                <span className="badge muted-badge">
                  {r.wins}V / {r.games}G
                </span>
              )}
              <AnimatedNumber className="badge elo-badge" value={r.elo} />
            </span>
          </li>
        ))}
      </ol>
    </main>
  )
}
