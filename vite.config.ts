import { defineConfig } from 'vitest/config'
import react from '@vitejs/plugin-react'
import { VitePWA } from 'vite-plugin-pwa'

// https://vite.dev/config/
export default defineConfig({
  test: {
    // I test integration su emulator girano a parte (`npm run test:emulator`,
    // config vitest.emulator.config.ts): servono auth/firestore/functions in
    // esecuzione, quindi restano fuori dal `vitest run` normale.
    // NB: i pattern sostituiscono i default di vitest → vanno ri-inclusi
    // node_modules/dist (con **/ per matchare anche functions/node_modules).
    exclude: ['**/node_modules/**', '**/dist/**', 'src/lib/emulator/**'],
  },
  plugins: [
    react(),
    VitePWA({
      registerType: 'autoUpdate',
      includeAssets: ['favicon.svg'],
      manifest: {
        name: 'Sportify',
        short_name: 'Sportify',
        description: 'Partite, classifiche ELO e scommesse virtuali in lire',
        lang: 'it',
        start_url: '/',
        display: 'standalone',
        orientation: 'portrait',
        background_color: '#1E1E1E',
        theme_color: '#1E1E1E',
        icons: [
          {
            src: 'pwa-192x192.png',
            sizes: '192x192',
            type: 'image/png',
          },
          {
            src: 'pwa-512x512.png',
            sizes: '512x512',
            type: 'image/png',
          },
          {
            src: 'pwa-maskable-512x512.png',
            sizes: '512x512',
            type: 'image/png',
            purpose: 'maskable',
          },
        ],
      },
      workbox: {
        globPatterns: ['**/*.{js,css,html,svg,png,ico,woff2}'],
        // SPA offline (Fase D): i deep link (es. /scommesse) riaprono la
        // shell precached; i dati vengono dalla cache di Firestore (SDK).
        navigateFallback: '/index.html',
        navigateFallbackDenylist: [/^\/\.netlify\//],
      },
    }),
  ],
})