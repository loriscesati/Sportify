import { useEffect, useRef, useState } from 'react'
import { prefersReducedMotion } from '../context/themeContext'

interface Props {
  value: number
  /** Mostra il segno esplicito (+N / −N): per i delta ELO. */
  signed?: boolean
  className?: string
  /** Durata del count-up in ms (ease-out). 0 = nessuna animazione. */
  duration?: number
}

/** Ease-out cubic: parte veloce, assesta piano. */
function easeOut(t: number): number {
  return 1 - Math.pow(1 - t, 3)
}

/** Numero che conta da 0 al mount e da vecchio a nuovo ai cambi valore,
 *  con formattazione it-IT. Reduced-motion (o rAF assente) → statico. */
export default function AnimatedNumber({
  value,
  signed = false,
  className,
  duration = 600,
}: Props) {
  const [display, setDisplay] = useState(0)
  // Ultimo valore mostrato: da lì riparte un eventuale nuovo anim.
  const shownRef = useRef(0)

  const noMotion =
    duration <= 0 ||
    prefersReducedMotion() ||
    typeof requestAnimationFrame !== 'function'

  useEffect(() => {
    if (noMotion) return // statico: si mostra direttamente `value`
    const from = shownRef.current
    if (from === value) return
    let raf = 0
    const start = performance.now()
    const tick = (now: number) => {
      const t = Math.min((now - start) / duration, 1)
      const v = Math.round(from + (value - from) * easeOut(t))
      shownRef.current = v
      setDisplay(v)
      if (t < 1) raf = requestAnimationFrame(tick)
    }
    raf = requestAnimationFrame(tick)
    return () => cancelAnimationFrame(raf)
  }, [value, duration, noMotion])

  const shown = noMotion ? value : display
  const text = Math.abs(shown).toLocaleString('it-IT')
  const sign = signed ? (shown > 0 ? '+' : shown < 0 ? '−' : '') : ''

  return (
    <span className={className}>
      {sign}
      {text}
    </span>
  )
}