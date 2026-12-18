import { useEffect, useState } from 'react'
import { Link } from 'react-router-dom'
import { useAuth } from '../context/authContext'
import AnimatedNumber from '../components/AnimatedNumber'
import { fetchMyBets, type Bet } from '../lib/bets'
import { dataErrorMessage } from '../lib/errors'

const STATUS_LABEL: Record<Bet['status'], string> = {
  pending: 'In gioco',
  won: 'Vinta 🎉',
  lost: 'Persa',
}

function formatDate(iso: string): string {
  const d = new Date(iso)
  return Number.isNaN(d.getTime()) ? iso : d.toLocaleDateString('it-IT', { day: '2-digit', month: '2-digit', year: 'numeric' })
}

/** Le mie scommesse: pendenti in cima, poi le più recenti. */
export default function MyBetsPage() {
  const { user, player } = useAuth()
  const [bets, setBets] = useState<Bet[] | null>(null)
  const [error, setError] = useState('')

  useEffect(() => {
    if (!user) return
    fetchMyBets(user.uid)
      .then(setBets)
      .catch((e) => setError(dataErrorMessage(e)))
  }, [user])

  const pending = bets?.filter((b) => b.status === 'pending') ?? []
  const settled = bets?.filter((b) => b.status !== 'pending') ?? []

  return (
    <main className="page">
      <h1>Le mie scommesse</h1>
      <p className="muted small left">
        Saldo: <strong><AnimatedNumber value={player?.lire ?? 0} /> lire</strong> ·{' '}
        <Link to="/scommesse">nuova scommessa</Link>
      </p>
      {error && <p className="error">{error}</p>}
      {bets === null && !error && <p className="muted">Caricamento…</p>}

      {bets?.length === 0 && <p className="muted">Nessuna scommessa: piazzane una!</p>}

      {pending.length > 0 && (
        <>
          <h2>In gioco</h2>
          <ul className="list">
            {pending.map((b) => (
              <li key={b.id} className="list-row">
                <div>
                  <span className="list-title">
                    {b.sportTitle ?? b.sport.toUpperCase()} · {formatDate(b.date)}
                  </span>
                  <span className="muted small left">
                    {b.team1DisplayName || b.team1.join(', ')} vs {b.team2DisplayName || b.team2.join(', ')} —
                    previsione {b.predictedWinner === 'Team1' ? 'S1' : 'S2'} · {b.betAmount.toLocaleString('it-IT')} L @{' '}
                    {b.odds.toFixed(2)}
                  </span>
                </div>
                <span className="muted">
                  +{Math.floor(b.potentialWin).toLocaleString('it-IT')} L
                </span>
              </li>
            ))}
          </ul>
        </>
      )}

      {settled.length > 0 && (
        <>
          <h2>Chiuse</h2>
          <ul className="list">
            {settled.map((b) => (
              <li key={b.id} className="list-row">
                <div>
                  <span className="list-title">
                    {b.sportTitle ?? b.sport.toUpperCase()} · {formatDate(b.date)}
                  </span>
                  <span className="muted small left">
                    {b.team1DisplayName || b.team1.join(', ')} vs {b.team2DisplayName || b.team2.join(', ')} —{' '}
                    {b.betAmount.toLocaleString('it-IT')} L @ {b.odds.toFixed(2)}
                  </span>
                </div>
                <span className={b.status === 'won' ? 'elo-up' : 'elo-down'}>
                  {STATUS_LABEL[b.status]}
                  {b.status === 'won' && ` +${Math.floor(b.potentialWin).toLocaleString('it-IT')}`}
                </span>
              </li>
            ))}
          </ul>
        </>
      )}
    </main>
  )
}