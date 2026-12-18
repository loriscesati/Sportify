/**
 * Defaults degli environment per i test in-process (Fase N roadmap).
 *
 * DA IMPORTARE PER PRIMO nei test/emulator helper: i moduli delle Netlify
 * Functions (lib/admin.ts) inizializzano firebase-admin all'import — senza
 * queste variabili (o la service account) il primo import esplode. L'ordine
 * di import ESM è top-down: importare questo modulo prima degli handler
 * garantisce che FIRESTORE_EMULATOR_HOST/FIREBASE_AUTH_EMULATOR_HOST siano
 * già impostate quando admin.ts viene caricato.
 */
process.env.FIRESTORE_EMULATOR_HOST ??= '127.0.0.1:8080'
process.env.FIREBASE_AUTH_EMULATOR_HOST ??= '127.0.0.1:9099'

export {}
