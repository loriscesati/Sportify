import { useState, type FormEvent } from 'react'
import { Link, useNavigate } from 'react-router-dom'
import { registerPlayer, INITIAL_LIRE } from '../lib/players'
import { authErrorMessage } from './LoginPage'

export default function RegisterPage() {
  const navigate = useNavigate()
  const [nome, setNome] = useState('')
  const [cognome, setCognome] = useState('')
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)

  async function onSubmit(e: FormEvent) {
    e.preventDefault()
    setError('')
    setBusy(true)
    try {
      await registerPlayer(email, password, nome, cognome)
      navigate('/')
    } catch (err) {
      setError(authErrorMessage(err))
    } finally {
      setBusy(false)
    }
  }

  return (
    <main className="auth-page">
      <h1 className="logo">
        Sport<span className="accent">ify</span>
      </h1>
      <form className="card" onSubmit={onSubmit}>
        <h2>Registrati</h2>
        <label>
          Nome
          <input value={nome} onChange={(e) => setNome(e.target.value)} required />
        </label>
        <label>
          Cognome
          <input value={cognome} onChange={(e) => setCognome(e.target.value)} required />
        </label>
        <label>
          Email
          <input
            type="email"
            value={email}
            onChange={(e) => setEmail(e.target.value)}
            autoComplete="email"
            required
          />
        </label>
        <label>
          Password
          <input
            type="password"
            value={password}
            onChange={(e) => setPassword(e.target.value)}
            autoComplete="new-password"
            minLength={6}
            required
          />
        </label>
        {error && <p className="error">{error}</p>}
        <button type="submit" className="btn primary" disabled={busy}>
          {busy ? 'Registrazione…' : `Crea account (+${INITIAL_LIRE} L.)`}
        </button>
        <p className="muted">
          Hai già un account? <Link to="/login">Accedi</Link>
        </p>
      </form>
    </main>
  )
}
