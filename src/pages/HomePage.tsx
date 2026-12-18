import { Link } from 'react-router-dom'
import { useAuth } from '../context/authContext'
import ThemeToggle from '../components/ThemeToggle'
import AnimatedNumber from '../components/AnimatedNumber'

/** Home: profilo del giocatore loggato + scorciatoie. */
export default function HomePage() {
  const { player, signOutUser } = useAuth()

  return (
    <main className="home-page">
      <ThemeToggle />
      <h1 className="logo">
        Sport<span className="accent">ify</span>
      </h1>
      {player && (
        <div className="card">
          <h2>
            Ciao, {player.nome} {player.cognome}!
          </h2>
          <p className="lire">
            <AnimatedNumber value={player.lire} />{' '}
            <span className="lira-symbol">£</span>
          </p>
          <p className="muted">
            ELO generale: {player.general_elo} · Partite giocate:{' '}
            {player.total_games_played}
          </p>
          <div className="btn-row">
            <Link className="btn primary" to="/nuova-partita">
              Registra partita
            </Link>
            <Link className="btn" to="/classifiche">
              Classifiche
            </Link>
          </div>
          <button className="btn" onClick={signOutUser}>
            Esci
          </button>
        </div>
      )}
    </main>
  )
}
