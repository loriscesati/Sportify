import { useEffect, useState } from 'react'
import { useAuth } from '../context/authContext'
import { useConfirmFlash } from '../hooks/useConfirmFlash'
import { createSport, fetchSports } from '../lib/sports'
import { dataErrorMessage } from '../lib/errors'
import {
  ELO_TYPE_LABEL,
  SCORE_TYPE_LABEL,
  sportKey,
  type EloType,
  type ScoreType,
  type Sport,
} from '../lib/types'

/** Gestione sport: elenco + creazione. */
export default function SportsPage() {
  const { user } = useAuth()
  const [sports, setSports] = useState<Sport[] | null>(null)
  const [error, setError] = useState('')
  const [saving, setSaving] = useState(false)
  const { confirmed, flash } = useConfirmFlash()

  const [name, setName] = useState('')
  const [eloType, setEloType] = useState<EloType>('oneVsOne')
  const [scoreType, setScoreType] = useState<ScoreType>('simple')

  useEffect(() => {
    fetchSports()
      .then(setSports)
      .catch((e) => setError(dataErrorMessage(e)))
  }, [])

  async function onCreate(e: React.FormEvent) {
    e.preventDefault()
    setError('')
    if (!sports) return
    const key = sportKey(name)
    if (!key) {
      setError('Inserisci il nome dello sport.')
      return
    }
    if (sports.some((s) => sportKey(s.name) === key)) {
      setError('Uno sport con questo nome esiste già.')
      return
    }
    setSaving(true)
    try {
      await createSport({ name: name.trim(), eloType, scoreType, creatorUid: user!.uid })
      setName('')
      setSports(await fetchSports())
      flash()
    } catch (err) {
      setError(dataErrorMessage(err))
    } finally {
      setSaving(false)
    }
  }

  return (
    <main className="page">
      <h1>Sport</h1>

      {error && <p className="error">{error}</p>}

      <div className="card">
        <h2>Nuovo sport</h2>
        <form onSubmit={onCreate} className="form">
          <label>
            Nome
            <input
              value={name}
              onChange={(e) => setName(e.target.value)}
              placeholder="es. Briscola Napoletana"
              maxLength={40}
              required
            />
          </label>
          <label>
            Tipo di partita
            <select value={eloType} onChange={(e) => setEloType(e.target.value as EloType)}>
              {(Object.keys(ELO_TYPE_LABEL) as EloType[]).map((k) => (
                <option key={k} value={k}>
                  {ELO_TYPE_LABEL[k]}
                </option>
              ))}
            </select>
          </label>
          <label>
            Tipo di punteggio
            <select
              value={scoreType}
              onChange={(e) => setScoreType(e.target.value as ScoreType)}
            >
              {(Object.keys(SCORE_TYPE_LABEL) as ScoreType[]).map((k) => (
                <option key={k} value={k}>
                  {SCORE_TYPE_LABEL[k]}
                </option>
              ))}
            </select>
          </label>
          <button
            className={`btn primary${confirmed ? ' confirmed' : ''}`}
            disabled={saving || !name.trim()}
          >
            {saving
              ? 'Salvataggio…'
              : confirmed
                ? '✓ Sport creato'
                : 'Crea sport'}
          </button>
        </form>
      </div>

      <h2>Sport esistenti</h2>
      {!sports && <p className="muted">Caricamento…</p>}
      {sports?.length === 0 && <p className="muted">Nessuno sport: creane uno qui sopra.</p>}
      <ul className="list">
        {sports?.map((s) => (
          <li key={s.id} className="list-row">
            <span className="list-title">{s.name}</span>
            <span className="badges">
              <span className="badge">{ELO_TYPE_LABEL[s.eloType] ?? s.eloType}</span>
              <span className="badge">{SCORE_TYPE_LABEL[s.scoreType] ?? s.scoreType}</span>
            </span>
          </li>
        ))}
      </ul>
    </main>
  )
}
