#!/usr/bin/env node
/**
 * Genera le PNG dell'icona PWA a partire dal design di public/favicon.svg
 * (rettangolo scuro arrotondato, anello azzurro, "S" oro).
 *
 * Le PNG sono committate in public/: questo script serve solo per
 * rigenerarle se cambia il design. Dipendenze solo-dev, volutamente fuori
 * da package.json (non servono a build/runtime dell'app):
 *
 *   npm i --no-save @resvg/resvg-js dejavu-fonts-ttf
 *   node scripts/generate-icons.mjs
 *
 * Varianti generate:
 *   - pwa-192x192.png / pwa-512x512.png        → purpose "any" (angoli
 *     arrotondati, trasparente fuori), come il favicon;
 *   - pwa-maskable-512x512.png                 → purpose "maskable":
 *     sfondo full-bleed (nessuna trasparenza) e anello+S entro la safe
 *     zone dell'80% (raggio anello esterno 20.5 su 32 < 25.6 richieste);
 *   - apple-touch-icon.png (180x180)           → full-bleed: iOS applica
 *     già la sua maschera squircle e usa l'icona anche come splash.
 *
 * Il glyph "S" del favicon usa font-family system-ui: nel renderer non
 * esiste, quindi qui si usa DejaVu Sans Bold (stessa intentone, peso bold).
 */
import { writeFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { Resvg } from '@resvg/resvg-js'

const root = join(dirname(fileURLToPath(import.meta.url)), '..')
const fontBold = join(root, 'node_modules', 'dejavu-fonts-ttf', 'ttf', 'DejaVuSans-Bold.ttf')

const BG = '#1E1E1E'
const RING = '#007BFF'
const GOLD = '#FFD700'

/** SVG dell'icona su viewBox 64x64 (geometria identica al favicon). */
function iconSvg(fullBleed) {
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">
  <rect width="64" height="64" rx="${fullBleed ? 0 : 14}" fill="${BG}"/>
  <circle cx="32" cy="32" r="18" fill="none" stroke="${RING}" stroke-width="5"/>
  <text x="32" y="40" font-family="DejaVu Sans" font-size="22" font-weight="bold" fill="${GOLD}" text-anchor="middle">S</text>
</svg>
`
}

function render(size, fullBleed) {
  const resvg = new Resvg(iconSvg(fullBleed), {
    font: {
      loadSystemFonts: false,
      fontFiles: [fontBold],
      defaultFontFamily: 'DejaVu Sans',
    },
    fitTo: { mode: 'width', value: size },
    background: 'rgba(0,0,0,0)',
  })
  return resvg.render().asPng()
}

const out = [
  ['pwa-192x192.png', 192, false],
  ['pwa-512x512.png', 512, false],
  ['pwa-maskable-512x512.png', 512, true],
  ['apple-touch-icon.png', 180, true],
]

for (const [name, size, fullBleed] of out) {
  const path = join(root, 'public', name)
  writeFileSync(path, render(size, fullBleed))
  console.log(`scritto public/${name} (${size}x${size})`)
}