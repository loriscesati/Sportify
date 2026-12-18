import { defineConfig } from 'vitest/config'

/**
 * Config dedicata ai test di integrazione sugli emulator Firebase
 * (`npm run test:emulator` → scripts/test-emulators.mjs avvia la suite e
 * lancia vitest con questa config).
 *
 * Sequentiali e single-fork: condividono lo stesso stato Firestore dell'
 * emulator e alcuni test dipendono dall'ordine (trigger asincroni, banco).
 */
export default defineConfig({
  test: {
    include: ['src/lib/emulator/**/*.test.ts'],
    environment: 'node',
    // firebase.ts si collega agli emulator se questa flag è presente
    // (vedi scripts/test-emulators.mjs, che la esporta anche come env).
    env: { VITE_EMULATORS: 'true' },
    testTimeout: 30_000,
    hookTimeout: 120_000,
    pool: 'forks',
    poolOptions: { forks: { singleFork: true } },
    fileParallelism: false,
  },
})
