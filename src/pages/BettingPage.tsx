import { useEffect, useMemo, useState } from 'react'
import { Link } from 'react-router-dom'
import { useAuth } from '../context/authContext'
import { useConfirmFlash } from '../hooks/useConfirmFlash'
import AnimatedNumber from '../components/AnimatedNumber'
import { fetchAllPlayers, shortName } from '../lib/players'
import { fetchSports } from '../lib/sports'
import { loadOddsContext, placeBet } from '../lib/bets'
import { dataErrorMessage, fnErrorMessage } from '../lib/errors'
import type { OddsResult } from '../lib/odds'
import type { Player, Sport } from '../lib/types'

type TeamSide = 'team1' | 'team2'

/**
 * Pagina "Scommesse": sport → i due sfidanti → vincitore previsto → lire.
 * Ogni squadra è UN singolo giocatore (decisione D1: scommesse solo 1v1).
 */
export default function BettingPage() {
  const { user, player, refreshPlayer } = useAuth()
  const [sports, setSports] = useState<Sport[]>([])
  const [players, setPlayers] = useState<Player[]>([])
  const [loadError, setLoadError] = useState('')

  const [sportId, setSportId] = useState('')
  const [side, setSide] = useState<TeamSide>('team1')
  const [team1, setTeam1] = useState('') // uid singolo (D1)
  const [team2, setTeam2] = useState('') // uid singolo (D1)
  const [predictedWinner, setPredictedWinner] = useState<'Team1' | 'Team2' | ''>('')
  const [amount, setAmount] = useState('')

  const [odds, setOdds] = useState<OddsResult | null>(null)
  const [oddsLoading, setOddsLoading] = useState(false)

  const [saving, setSaving] = useState(false)
  const [error, setError] = useState('')
  const [placed, setPlaced] = useState<{
    odds: number
    potentialWin: number
    lireBalance: number
  } | null>(null)
  const { confirmed, flash } = useConfirmFlash()

  const sport = useMemo(() => sports.find((s) => s.id === sportId), [sports, sportId])
  const balance = player?.lire ?? 0

  useEffect(() => {
    Promise.all([fetchSports(), fetchAllPlayers()])
      .then(([s, p]) => {
        // Scommesse solo per sport 1 contro 1: le partite free-for-all non
        // hanno `winnerId` 'Team1'/'Team2', quindi una scommessa sopra non
        // potrebbe mai essere liquidata (stesso guard nel callable placeBet).
        setSports(s.filter((sp) => sp.eloType === 'oneVsOne'))
        setPlayers(p)
      })
      .catch((e) => setLoadError(dataErrorMessage(e)))
  }, [])

  // Reset quando cambia lo sport.
  useEffect(() => {
    setTeam1('')
    setTeam2('')
    setPredictedWinner('')
    setAmount('')
    setOdds(null)
    setError('')
  }, [sportId])

  // Se uno sfidante resta vuoto, azzera la predizione del vincitore.
  useEffect(() => {
    if (!team1 || !team2 || team1 === team2) setPredictedWinner('')
  }, [team1, team2])

  // Anteprima quote: appena i due sfidanti sono scelti.
  useEffect(() => {
    if (!sport || !team1 || !team2 || team1 === team2) {
      setOdds(null)
      return
    }
    let cancelled = false
    setOddsLoading(true)
    loadOddsContext(sport)
      .then(({ preview }) => {
        if (cancelled) return
        const t1 = players.find((p) => p.id === team1)
        const t2 = players.find((p) => p.id === team2)
        if (!t1 || !t2) {
          setOdds(null)
          return
        }
        setOdds(preview([t1], [t2]))
      })
      .catch(() => {
        if (!cancelled) setOdds(null)
      })
      .finally(() => {
        if (!cancelled) setOddsLoading(false)
      })
    return () => {
      cancelled = true
    }
  }, [sport, team1, team2, players])

  // Assegna un giocatore al lato corrente (toggle: ri-cliccando lo rimuove).
  // Un giocatore non può stare in entrambe le squadre.
  function selectPlayer(id: string) {
    if (side === 'team1') {
      if (team2 === id) return
      setTeam1((prev) => (prev === id ? '' : id))
    } else {
      if (team1 === id) return
      setTeam2((prev) => (prev === id ? '' : id))
    }
  }

  const amountNum = Number(amount)
  const validAmount =
    amount.trim() !== '' && Number.isInteger(amountNum) && amountNum >= 1 && amountNum <= 1_000_000
  const chosenOdds =
    odds && odds.available && predictedWinner
      ? predictedWinner === 'Team1' ? odds.team1 : odds.team2
      : 0
  const potentialWin = validAmount && chosenOdds > 0 ? Math.floor(amountNum * chosenOdds) : 0

  const canSubmit =
    !!user &&
    !!sport &&
    team1 !== '' &&
    team2 !== '' &&
    team1 !== team2 &&
    predictedWinner !== '' &&
    validAmount &&
    amountNum <= balance &&
    !!odds?.available

  async function onSubmit(e: React.FormEvent) {
    e.preventDefault()
    if (!sport || !canSubmit) return
    setSaving(true)
    setError('')
    try {
      const res = await placeBet({
        sport,
        team1: [team1],
        team2: [team2],
        predictedWinner: predictedWinner as 'Team1' | 'Team2',
        betAmount: amountNum,
      })
      await refreshPlayer()
      // Flash di conferma sul bottone, poi vista "scommessa piazzata".
      flash()
      setTimeout(() => {
        setPlaced({
          odds: predictedWinner === 'Team1' ? res.odds.team1 : res.odds.team2,
          potentialWin: res.potentialWin,
          lireBalance: res.lireBalance,
        })
      }, 650)
    } catch (err) {
      setError(fnErrorMessage(err))
    } finally {
      setSaving(false)
    }
  }

  if (placed) {
    return (
      <main className="page">
        <h1>Scommessa piazzata 🎲</h1>
        <p className="muted">
          Quota {placed.odds.toFixed(2)} · vincita potenziale{' '}
          <strong>{placed.potentialWin.toLocaleString('it-IT')} lire</strong>
        </p>
        <p className="muted">Saldo: {placed.lireBalance.toLocaleString('it-IT')} lire</p>
        <div className="btn-row">
          <button
            className="btn"
            onClick={() => {
              setPlaced(null)
              setTeam1('')
              setTeam2('')
              setPredictedWinner('')
              setAmount('')
              setOdds(null)
            }}
          >
            Un'altra scommessa
          </button>
          <Link className="btn primary" to="/mie-scommesse">
            Le mie scommesse
          </Link>
        </div>
      </main>
    )
  }

  const nameOf = (id: string) => {
    const p = players.find((x) => x.id === id)
    return p ? shortName(p) : id.slice(0, 6)
  }

  return (
    <main className="page">
      <h1>Scommesse</h1>
      <p className="muted small left">
        Saldo: <strong><AnimatedNumber value={balance} /> lire</strong> ·{' '}
        <Link to="/mie-scommesse">le mie scommesse</Link>
      </p>
      <p className="muted small left">
        Si scommette solo su sfide 1 contro 1: un giocatore per squadra.
      </p>
      {loadError && <p className="error">{loadError}</p>}
      {error && <p className="error">{error}</p>}

      <form onSubmit={onSubmit} className="form card">
        <label>
          Sport
          <select
            value={sportId}
            onChange={(e) => setSportId(e.target.value)}
            required
          >
            <option value="">— Seleziona —</option>
            {sports.map((s) => (
              <option key={s.id} value={s.id}>
                {s.name}
              </option>
            ))}
          </select>
        </label>

        {sport && (
          <>
            <fieldset className="fieldset">
              <legend>Sfidante da aggiungere</legend>
              <div className="btn-row">
                <button
                  type="button"
                  className={`btn${side === 'team1' ? ' primary' : ''}`}
                  onClick={() => setSide('team1')}
                >
                  Squadra 1
                </button>
                <button
                  type="button"
                  className={`btn${side === 'team2' ? ' primary' : ''}`}
                  onClick={() => setSide('team2')}
                >
                  Squadra 2
                </button>
              </div>
              <p className="muted small left">
                Seleziona il lato, poi tocca il giocatore (ri-toccandolo lo rimuovi).
              </p>
              <div className="chips">
                {players.map((p) => {
                  const on1 = team1 === p.id
                  const on2 = team2 === p.id
                  return (
                    <button
                      type="button"
                      key={p.id}
                      className={`chip${on1 || on2 ? ' on' : ''}`}
                      onClick={() => selectPlayer(p.id)}
                    >
                      {p.nome} {p.cognome}
                      {on1 && ' ·S1'}
                      {on2 && ' ·S2'}
                    </button>
                  )
                })}
              </div>
            </fieldset>

            {(team1 !== '' || team2 !== '') && (
              <div className="score-list">
                <p className="muted small left">
                  Squadra 1: {team1 !== '' ? nameOf(team1) : '—'}
                  <br />
                  Squadra 2: {team2 !== '' ? nameOf(team2) : '—'}
                </p>
              </div>
            )}

            {team1 !== '' && team2 !== '' && (
              <fieldset className="fieldset">
                <legend>Chi vinci?</legend>
                <div className="score-list">
                  <label className="score-item radio">
                    <input
                      type="radio"
                      name="pw"
                      checked={predictedWinner === 'Team1'}
                      onChange={() => setPredictedWinner('Team1')}
                    />
                    <span>
                      Squadra 1{odds?.available ? ` (quota ${odds.team1.toFixed(2)})` : ''}
                    </span>
                  </label>
                  <label className="score-item radio">
                    <input
                      type="radio"
                      name="pw"
                      checked={predictedWinner === 'Team2'}
                      onChange={() => setPredictedWinner('Team2')}
                    />
                    <span>
                      Squadra 2{odds?.available ? ` (quota ${odds.team2.toFixed(2)})` : ''}
                    </span>
                  </label>
                </div>
                {oddsLoading && <p className="muted small left">Calcolo quote…</p>}
                {odds && !odds.available && (
                  <p className="error small left">{odds.reason ?? 'Quote non disponibili'}</p>
                )}
              </fieldset>
            )}

            <label>
              Puntata (lire, intero)
              <input
                type="number"
                inputMode="numeric"
                min={1}
                max={1_000_000}
                step={1}
                value={amount}
                onChange={(e) => setAmount(e.target.value)}
                placeholder={`max ${Math.min(balance, 1_000_000).toLocaleString('it-IT')}`}
                required
              />
            </label>
            {amount.trim() !== '' && !validAmount && (
              <p className="error small left">Inserisci un intero tra 1 e 1.000.000</p>
            )}
            {validAmount && amountNum > balance && (
              <p className="error small left">Saldo insufficiente</p>
            )}
            {potentialWin > 0 && (
              <p className="muted small left">
                Vincita potenziale: <strong>{potentialWin.toLocaleString('it-IT')} lire</strong>
              </p>
            )}
          </>
        )}

        <button
          className={`btn primary${confirmed ? ' confirmed' : ''}`}
          disabled={!canSubmit || saving || confirmed}
        >
          {saving ? 'Piazzata…' : confirmed ? '✓ Piazzata' : 'Piazza scommessa'}
        </button>
      </form>
    </main>
  )
}