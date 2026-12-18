import { useCallback, useEffect, useState, type ReactNode } from 'react'
import {
  ThemeContext,
  prefersReducedMotion,
  type Theme,
  type WipeOrigin,
} from './themeContext'

const STORAGE_KEY = 'sportify:theme'

/** Tema iniziale: preferenza salvata, altrimenti sistema. */
function initialTheme(): Theme {
  try {
    const saved = localStorage.getItem(STORAGE_KEY)
    if (saved === 'light' || saved === 'dark') return saved
  } catch {
    // localStorage non disponibile (es. test node): si usa il sistema.
  }
  return typeof matchMedia === 'function' &&
    matchMedia('(prefers-color-scheme: light)').matches
    ? 'light'
    : 'dark'
}

/** Applica il tema all'elemento radice (sincrono col DOM, per le VT). */
function applyTheme(theme: Theme) {
  document.documentElement.dataset.theme = theme
  // Barra di stato iOS/Android segue il tema.
  document
    .querySelector('meta[name="theme-color"]')
    ?.setAttribute('content', theme === 'dark' ? '#1E1E1E' : '#F2F3F5')
}

export function ThemeProvider({ children }: { children: ReactNode }) {
  const [theme, setThemeState] = useState<Theme>(initialTheme)

  // Allineamento DOM ↔ stato (il tema è applicato dallo script
  // anti-FOUC in index.html; questo copre anche il primo render).
  useEffect(() => {
    applyTheme(theme)
  }, [theme])

  const setTheme = useCallback((next: Theme, origin?: WipeOrigin) => {
    const commit = () => {
      applyTheme(next)
      try {
        localStorage.setItem(STORAGE_KEY, next)
      } catch {
        // persistenza best-effort
      }
    }
    const supportsVT =
      typeof document.startViewTransition === 'function' &&
      origin !== undefined &&
      !prefersReducedMotion()
    if (supportsVT) {
      // Wipe a cerchio dal punto del tap (CSS: ::view-transition-new).
      const root = document.documentElement
      root.style.setProperty('--wipe-x', `${origin!.x}px`)
      root.style.setProperty('--wipe-y', `${origin!.y}px`)
      document.startViewTransition(commit)
    } else {
      commit()
    }
    setThemeState(next)
  }, [])

  return (
    <ThemeContext.Provider value={{ theme, setTheme }}>
      {children}
    </ThemeContext.Provider>
  )
}
