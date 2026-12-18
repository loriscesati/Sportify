import { type CSSProperties } from 'react'
import { NavLink, useLocation } from 'react-router-dom'

const tabs = [
  { to: '/', label: 'Profilo', icon: '🏠', end: true },
  { to: '/sport', label: 'Sport', icon: '🎯' },
  { to: '/nuova-partita', label: 'Partita', icon: '➕' },
  { to: '/storico', label: 'Storico', icon: '📜' },
  { to: '/scommesse', label: 'Scommesse', icon: '🎲' },
  { to: '/classifiche', label: 'Classifiche', icon: '🏆' },
]

/** Barra di navigazione in basso (stile app mobile, per la PWA).
 *  Dietro le tab scorre una pillola (span assoluto) che si trasla
 *  sull'indice attivo; l'indice viaggia come variabile CSS e
 *  l'animazione (ease-spring) sta in `.nav-pill`. */
export default function BottomNav() {
  const { pathname } = useLocation()
  const activeIndex = Math.max(
    tabs.findIndex((t) =>
      t.end ? pathname === t.to : pathname.startsWith(t.to),
    ),
    0,
  )

  return (
    <nav
      className="bottom-nav"
      style={{ '--nav-active': activeIndex } as CSSProperties}
    >
      <span className="nav-pill" aria-hidden />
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