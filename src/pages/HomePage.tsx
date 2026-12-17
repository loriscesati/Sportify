import { useAuth } from '../context/AuthContext'

/** Home minima della Fase 0: mostra il profilo del giocatore loggato. */
export default function HomePage() {
  const { player, signOutUser } = useAuth()

  return (
    <main className="home-page">
      <h1 className="logo">
        Sport<span className="accent">ify</span>
      </h1>
      {player && (
        <div className="card">
          <h2>
            Ciao, {player.nome} {player.cognome}!
          </h2>
          <p className="lire">
            {player.lire.toLocaleString('it-IT')} <span className="lira-symbol">£</span>
          </p>
          <p className="muted">
            ELO generale: {player.general_elo} · Partite giocate:{' '}
            {player.total_games_played}
          </p>
          <p className="muted small">
            (Le sezioni partite, classifiche e scommesse arrivano nelle prossime fasi.)
          </p>
          <button className="btn" onClick={signOutUser}>
            Esci
          </button>
        </div>
      )}
    </main>
  )
}
