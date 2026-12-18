import { useEffect, useRef } from 'react'
import { prefersReducedMotion } from '../context/themeContext'

const COLORS = ['#ffd700', '#007bff', '#53e89b', '#ff8a3d']
const PARTICLES = 120
const LIFETIME_FRAMES = 110

type Particle = {
  x: number
  y: number
  vx: number
  vy: number
  size: number
  rot: number
  vr: number
  color: string
  circle: boolean
}

/** Burst di coriandoli: canvas a piena schermo, una tantum al mount
 *  (si monta solo nel riepilogo partita vinto). Zero dipendenze. */
export default function ConfettiBurst() {
  const ref = useRef<HTMLCanvasElement>(null)

  useEffect(() => {
    const canvas = ref.current
    const ctx = canvas?.getContext('2d')
    if (!canvas || !ctx || prefersReducedMotion()) return

    const dpr = window.devicePixelRatio || 1
    const w = (canvas.width = window.innerWidth * dpr)
    const h = (canvas.height = window.innerHeight * dpr)

    // Esplosione dal centro-superiore, come in un popper.
    const parts: Particle[] = Array.from({ length: PARTICLES }, (_, i) => {
      const angle = Math.random() * Math.PI * 2
      const speed = (4 + Math.random() * 7) * dpr
      return {
        x: w / 2,
        y: h * 0.32,
        vx: Math.cos(angle) * speed,
        vy: Math.sin(angle) * speed - 5 * dpr,
        size: (4 + Math.random() * 5) * dpr,
        rot: Math.random() * Math.PI,
        vr: (Math.random() - 0.5) * 0.35,
        color: COLORS[i % COLORS.length],
        circle: Math.random() < 0.35,
      }
    })

    let raf = 0
    let frames = 0
    const tick = () => {
      frames++
      ctx.clearRect(0, 0, w, h)
      for (const p of parts) {
        p.vy += 0.22 * dpr // gravità
        p.vx *= 0.985 // attrito
        p.x += p.vx
        p.y += p.vy
        p.rot += p.vr
        ctx.save()
        ctx.translate(p.x, p.y)
        ctx.rotate(p.rot)
        ctx.fillStyle = p.color
        if (p.circle) {
          ctx.beginPath()
          ctx.arc(0, 0, p.size / 2.4, 0, Math.PI * 2)
          ctx.fill()
        } else {
          ctx.fillRect(-p.size / 2, -p.size / 4, p.size, p.size / 2)
        }
        ctx.restore()
      }
      if (frames < LIFETIME_FRAMES) raf = requestAnimationFrame(tick)
      else ctx.clearRect(0, 0, w, h)
    }
    raf = requestAnimationFrame(tick)
    return () => cancelAnimationFrame(raf)
  }, [])

  return <canvas ref={ref} className="confetti-canvas" aria-hidden />
}