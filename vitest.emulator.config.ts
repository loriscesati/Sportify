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
    testTimeout: 30_000,
    hookTimeout: 120_000,
    pool: 'forks',
    poolOptions: { forks: { singleFork: true } },
    fileParallelism: false,
  },
})
