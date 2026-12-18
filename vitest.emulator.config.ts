import { defineConfig } from 'vitest/config'

/**
 * Config dedicata ai test di integrazione sugli emulator Firebase
 * (`npm run test:emulator` → scripts/test-emulators.mjs avvia la suite e
 * lancia vitest con questa config).
 *
 * Sequentiali su un singolo worker: condividono lo stesso stato Firestore
 * dell'emulator e alcuni test dipendono dall'ordine (banco, backlog).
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
    // In Vitest ≥4 `fileParallelism: false` forza `maxWorkers` a 1 (singolo
    // worker, file in sequenza): sostituisce il vecchio
    // `poolOptions.forks.singleFork`, rimosso (deprecato e ignorato).
    fileParallelism: false,
  },
})
