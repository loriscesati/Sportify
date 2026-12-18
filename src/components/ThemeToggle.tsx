import { useTheme } from '../context/themeContext'

/** Icona ☀/🌙 in alto a destra: cambia tema con wipe dal punto del tap. */
export default function ThemeToggle() {
  const { theme, setTheme } = useTheme()

  return (
    <button
      type="button"
      className="theme-toggle"
      aria-label={theme === 'dark' ? 'Passa al tema chiaro' : 'Passa al tema scuro'}
      onClick={(e) => {
        // Wipe a cerchio dal centro del bottone (coordinate viewport).
        const rect = e.currentTarget.getBoundingClientRect()
        setTheme(theme === 'dark' ? 'light' : 'dark', {
          x: rect.left + rect.width / 2,
          y: rect.top + rect.height / 2,
        })
      }}
    >
      {theme === 'dark' ? '☀️' : '🌙'}
    </button>
  )
}