import { useEffect, useState, type ReactNode } from 'react'
import { onAuthStateChanged, type User } from 'firebase/auth'
import { auth } from '../lib/firebase'
import { logoutPlayer } from '../lib/auth'
import { fetchPlayer } from '../lib/players'
import type { Player } from '../lib/types'
import { AuthContext } from './authContext'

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
    await logoutPlayer()
  }

  return (
    <AuthContext.Provider value={{ user, player, loading, refreshPlayer, signOutUser }}>
      {children}
    </AuthContext.Provider>
  )
}
