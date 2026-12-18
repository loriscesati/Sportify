import { NavLink } from 'react-router-dom'

const tabs = [
  { to: '/', label: 'Profilo', icon: '🏠', end: true },
  { to: '/sport', label: 'Sport', icon: '🎯' },
  { to: '/nuova-partita', label: 'Partita', icon: '➕' },
  { to: '/storico', label: 'Storico', icon: '📜' },
  { to: '/scommesse', label: 'Scommesse', icon: '🎲' },
  { to: '/classifiche', label: 'Classifiche', icon: '🏆' },
]

/** Barra di navigazione in basso (stile app mobile, per la PWA). */
export default function BottomNav() {
  return (
    <nav className="bottom-nav">
      {tabs.map((t) => (
        <NavLink
          key={t.to}
          to={t.to}
          end={t.end}
          className={({ isActive }) => `nav-item${isActive ? ' active' : ''}`}
        >
          <span className="nav-icon" aria-hidden>
            {t.icon}
          </span>
          <span className="nav-label">{t.label}</span>
        </NavLink>
      ))}
    </nav>
  )
}
