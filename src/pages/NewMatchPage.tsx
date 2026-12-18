import { useEffect, useMemo, useState } from 'react'
import { Link } from 'react-router-dom'
import { useAuth } from '../context/authContext'
import { useConfirmFlash } from '../hooks/useConfirmFlash'
import { fetchAllPlayers } from '../lib/players'
import { recordMatch } from '../lib/matches'
import { fetchSports } from '../lib/sports'
import { dataErrorMessage } from '../lib/errors'
import ConfettiBurst from '../components/ConfettiBurst'
import AnimatedNumber from '../components/AnimatedNumber'
import type { MatchResult } from '../lib/match-elo'
import {
  ELO_TYPE_LABEL,
  SCORE_TYPE_LABEL,
  type Player,
  type Sport,
} from '../lib/types'

type Summary = {
  eloChanges: Record<string, number>
  sportName: string
  /** Il delta ELO dell'utente loggato è positivo → ha vinto (coriandoli). */
  iWon: boolean
} | null

/** Pagina "Nuova partita": sport → partecipanti → risultato. */
export default function NewMatchPage() {
  const { user } = useAuth()
  const [sports, setSports] = useState<Sport[]>([])
  const [players, setPlayers] = useState<Player[]>([])
  const [loadError, setLoadError] = useState('')

  const [sportId, setSportId] = useState('')
  const [selected, setSelected] = useState<string[]>([])
  // Punteggi: un valore per partecipante selected (1v1: [A, B]; FFA: tutti).
  const [scores, setScores] = useState<string[]>([])
  const [winnerIdx, setWinnerIdx] = useState<number | null>(null)

  const [saving, setSaving] = useState(false)
  const [error, setError] = useState('')
  const [summary, setSummary] = useState<Summary>(null)
  const { confirmed, flash } = useConfirmFlash()

  const sport = useMemo(
    () => sports.find((s) => s.id === sportId),
    [sports, sportId],
  )
  const oneVsOne = sport?.eloType === 'oneVsOne'
  const scoredMode = !!sport && sport.scoreType !== 'winnerTakesAll'
  const countdown = sport?.scoreType === 'countdown'
  const scoreLabel = sport?.scoreType === 'sets' ? 'Set' : 'Punti'

  useEffect(() => {
    Promise.all([fetchSports(), fetchAllPlayers()])
      .then(([s, p]) => {
        setSports(s)
        setPlayers(p)
      })
      .catch((e) => setLoadError(dataErrorMessage(e)))
  }, [])

  // Reset risultati quando cambiano sport o partecipanti.
  useEffect(() => {
    setScores(Array(selected.length).fill(''))
    setWinnerIdx(null)
  }, [sportId, selected])

  function togglePlayer(id: string) {
    setSelected((prev) => {
      const max = oneVsOne ? 2 : Infinity
      if (prev.includes(id)) return prev.filter((x) => x !== id)
      if (prev.length >= max) return prev // 1v1: massimo 2
      return [...prev, id]
    })
  }

  const canSubmit =
    !!sport &&
    !!user &&
    selected.length >= 2 &&
    (scoredMode
      ? scores.length === selected.length &&
        scores.every((s) => s.trim() !== '' && Number.isFinite(Number(s)))
      : winnerIdx !== null)

  async function onSubmit(e: React.FormEvent) {
    e.preventDefault()
    if (!sport || !user || !canSubmit) return
    setSaving(true)
    setError('')
    try {
      const result: MatchResult = scoredMode
        ? { kind: 'scores', scores: scores.map((s) => Math.trunc(Number(s))) }
        : { kind: 'winner', winnerIndex: winnerIdx as number }
      const outcome = await recordMatch({ sport, playerIds: selected, result }, user.uid)
      // Flash di conferma sul bottone, poi vista riepilogo.
      flash()
      setTimeout(() => {
        setSummary({
          eloChanges: outcome.eloChanges,
          sportName: sport.name,
          iWon: (outcome.eloChanges[user.uid] ?? 0) > 0,
        })
      }, 650)
    } catch (err) {
      setError(dataErrorMessage(err))
    } finally {
      setSaving(false)
    }
  }

  if (summary) {
    return (
      <main className="page">
        {summary.iWon && <ConfettiBurst />}
        <h1>Partita registrata 🎉</h1>
        <p className="muted">{summary.sportName}</p>
        <ul className="list">
          {selected.map((id) => {
            const p = players.find((x) => x.id === id)
            const d = summary.eloChanges[id] ?? 0
            return (
              <li key={id} className="list-row">
                <span className="list-title">
                  {p ? `${p.nome} ${p.cognome}` : id}
                </span>
                <AnimatedNumber
                  className={d > 0 ? 'elo-up' : d < 0 ? 'elo-down' : 'muted'}
                  value={d}
                  signed
                />
              </li>
            )
          })}
        </ul>
        <div className="btn-row">
          <button
            className="btn"
            onClick={() => {
              setSummary(null)
              setSelected([])
              setScores([])
              setWinnerIdx(null)
            }}
          >
            Un'altra partita
          </button>
          <Link className="btn primary" to="/storico">
            Vai allo storico
          </Link>
        </div>
      </main>
    )
  }

  return (
    <main className="page">
      <h1>Nuova partita</h1>
      {loadError && <p className="error">{loadError}</p>}
      {error && <p className="error">{error}</p>}

      <form onSubmit={onSubmit} className="form card">
        <label>
          Sport
          <select
            value={sportId}
            onChange={(e) => {
              setSportId(e.target.value)
              setSelected([])
            }}
            required
          >
            <option value="">— Seleziona —</option>
            {sports.map((s) => (
              <option key={s.id} value={s.id}>
                {s.name} ({ELO_TYPE_LABEL[s.eloType]})
              </option>
            ))}
          </select>
        </label>

        {sport && (
          <>
            <p className="muted small left">
              {ELO_TYPE_LABEL[sport.eloType]} · {SCORE_TYPE_LABEL[sport.scoreType]}
              {countdown && ' — vince chi ha meno punti'}
            </p>

            <fieldset className="fieldset">
              <legend>
                Giocatori {oneVsOne ? '(2)' : '(almeno 2)'}
              </legend>
              <div className="chips">
                {players.map((p) => {
                  const on = selected.includes(p.id)
                  return (
                    <button
                      type="button"
                      key={p.id}
                      className={`chip${on ? ' on' : ''}`}
                      onClick={() => togglePlayer(p.id)}
                    >
                      {p.nome} {p.cognome}
                    </button>
                  )
                })}
              </div>
            </fieldset>

            {scoredMode && selected.length >= 2 && (
              <fieldset className="fieldset">
                <legend>{oneVsOne ? `Risultato (${scoreLabel.toLowerCase()})` : 'Punteggi'}</legend>
                <div className={oneVsOne ? 'score-row' : 'score-list'}>
                  {selected.map((id, i) => {
                    const p = players.find((x) => x.id === id)
                    return (
                      <label key={id} className="score-item">
                        <span>{p ? `${p.nome} ${p.cognome}` : id}</span>
                        <input
                          type="number"
                          inputMode="numeric"
                          min={0}
                          value={scores[i] ?? ''}
                          onChange={(e) =>
                            setScores((prev) => {
                              const next = [...prev]
                              next[i] = e.target.value
                              return next
                            })
                          }
                          required
                        />
                      </label>
                    )
                  })}
                </div>
                {oneVsOne && (
                  <p className="muted small left">
                    {countdown
                      ? 'Vince chi ha il punteggio più basso.'
                      : 'Vince chi ha il punteggio più alto; a pari merito è un pareggio.'}
                  </p>
                )}
              </fieldset>
            )}

            {!scoredMode && selected.length >= 2 && (
              <fieldset className="fieldset">
                <legend>{oneVsOne ? 'Chi ha vinto?' : 'Chi ha vinto? (gli altri perdono)'}</legend>
                <div className="score-list">
                  {selected.map((id, i) => {
                    const p = players.find((x) => x.id === id)
                    return (
                      <label key={id} className="score-item radio">
                        <input
                          type="radio"
                          name="winner"
                          checked={winnerIdx === i}
                          onChange={() => setWinnerIdx(i)}
                        />
                        <span>{p ? `${p.nome} ${p.cognome}` : id}</span>
                      </label>
                    )
                  })}
                </div>
              </fieldset>
            )}
          </>
        )}

        <button
          className={`btn primary${confirmed ? ' confirmed' : ''}`}
          disabled={!canSubmit || saving || confirmed}
        >
          {saving ? 'Registrazione…' : confirmed ? '✓ Registrata' : 'Registra partita'}
        </button>
      </form>
    </main>
  )
}
