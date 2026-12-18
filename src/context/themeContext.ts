import { createContext, useContext } from 'react'

export type Theme = 'dark' | 'light'

/** Origine del tap, per il wipe della transizione tema (coordinate viewport). */
export type WipeOrigin = { x: number; y: number }

export interface ThemeContextValue {
  theme: Theme
  /** Cambia tema; se `origin` è passata e il browser supporta le View
   *  Transitions, il cambio si diffonde a cerchio da quel punto. */
  setTheme: (theme: Theme, origin?: WipeOrigin) => void
}

export const ThemeContext = createContext<ThemeContextValue | undefined>(
  undefined,
)

/** True se l'utente ha chiesto meno animazioni in sistema. */
export function prefersReducedMotion(): boolean {
  return (
    typeof matchMedia === 'function' &&
    matchMedia('(prefers-reduced-motion: reduce)').matches
  )
}

export function useTheme(): ThemeContextValue {
  const ctx = useContext(ThemeContext)
  if (!ctx) throw new Error('useTheme deve essere usato dentro <ThemeProvider>')
  return ctx
}
