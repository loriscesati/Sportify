import { useState, type FormEvent } from 'react'
import { Link, useNavigate } from 'react-router-dom'
import { loginPlayer } from '../lib/players'

/** Traduce gli errori di Firebase Auth in messaggi Italiani. */
export function authErrorMessage(err: unknown): string {
  const code = (err as { code?: string })?.code ?? ''
  switch (code) {
    case 'auth/invalid-email':
      return 'Indirizzo email non valido.'
    case 'auth/user-disabled':
      return 'Questo account è stato disabilitato.'
    case 'auth/user-not-found':
    case 'auth/wrong-password':
    case 'auth/invalid-credential':
      return 'Email o password errati.'
    case 'auth/email-already-in-use':
      return 'Email già registrata. Prova ad accedere.'
    case 'auth/weak-password':
      return 'Password troppo debole (minimo 6 caratteri).'
    case 'auth/too-many-requests':
      return 'Troppi tentativi. Riprova più tardi.'
    case 'auth/network-request-failed':
      return 'Errore di rete. Controlla la connessione.'
    default:
      return err instanceof Error ? err.message : 'Errore inatteso. Riprova.'
  }
}

export default function LoginPage() {
  const navigate = useNavigate()
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)

  async function onSubmit(e: FormEvent) {
    e.preventDefault()
    setError('')
    setBusy(true)
    try {
      await loginPlayer(email, password)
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
        <h2>Accedi</h2>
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
            autoComplete="current-password"
            required
          />
        </label>
        {error && <p className="error">{error}</p>}
        <button type="submit" className="btn primary" disabled={busy}>
          {busy ? 'Accesso…' : 'Entra'}
        </button>
        <p className="muted">
          Non hai un account? <Link to="/register">Registrati</Link>
        </p>
        <p className="muted small">
          (Vecchi utenti: usate la stessa email/password della vecchia app)
        </p>
      </form>
    </main>
  )
}
