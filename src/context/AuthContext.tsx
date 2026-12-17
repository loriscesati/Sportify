import {
  createContext,
  useContext,
  useEffect,
  useState,
  type ReactNode,
} from 'react'
import { onAuthStateChanged, type User } from 'firebase/auth'
import { auth } from '../lib/firebase'
import { fetchPlayer, type Player } from '../lib/players'

interface AuthContextValue {
  user: User | null
  player: Player | null
  loading: boolean
  refreshPlayer: () => Promise<void>
  signOutUser: () => Promise<void>
}

const AuthContext = createContext<AuthContextValue | undefined>(undefined)

export function AuthProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<User | null>(null)
  const [player, setPlayer] = useState<Player | null>(null)
  const [loading, setLoading] = useState(true)

  useEffect(
    () =>
      onAuthStateChanged(auth, async (u) => {
        setUser(u)
        if (u) {
          try {
            setPlayer(await fetchPlayer(u.uid))
          } catch (e) {
            console.error('Errore caricamento giocatore:', e)
            setPlayer(null)
          }
        } else {
          setPlayer(null)
        }
        setLoading(false)
      }),
    [],
  )

  async function refreshPlayer() {
    if (user) setPlayer(await fetchPlayer(user.uid))
  }

  async function signOutUser() {
    await auth.signOut()
  }

  return (
    <AuthContext.Provider value={{ user, player, loading, refreshPlayer, signOutUser }}>
      {children}
    </AuthContext.Provider>
  )
}

export function useAuth(): AuthContextValue {
  const ctx = useContext(AuthContext)
  if (!ctx) throw new Error('useAuth deve essere usato dentro <AuthProvider>')
  return ctx
}
