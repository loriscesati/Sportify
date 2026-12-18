import { createContext, useContext } from 'react'
import type { User } from 'firebase/auth'
import type { Player } from '../lib/types'

export interface AuthContextValue {
  user: User | null
  player: Player | null
  loading: boolean
  refreshPlayer: () => Promise<void>
  signOutUser: () => Promise<void>
}

export const AuthContext = createContext<AuthContextValue | undefined>(
  undefined,
)

export function useAuth(): AuthContextValue {
  const ctx = useContext(AuthContext)
  if (!ctx) throw new Error('useAuth deve essere usato dentro <AuthProvider>')
  return ctx
}
