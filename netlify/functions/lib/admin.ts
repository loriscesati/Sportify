/**
 * Inizializzazione Admin SDK per le Netlify Functions.
 *
 * - In produzione (Netlify): la service account JSON viaggia nel secret
 *   `FIREBASE_SERVICE_ACCOUNT` (variante d'ambiente, mai nel repo).
 * - Nei test su emulator: nessuna service account; le env
 *   `FIRESTORE_EMULATOR_HOST` / `FIREBASE_AUTH_EMULATOR_HOST` fanno sì che
 *   l'Admin SDK parli con gli emulator (token non firmati; il projectId
 *   locale è fittizio perché le richieste vanno all'host delle env).
 */
import { cert, getApps, initializeApp } from 'firebase-admin/app'
import { getAuth } from 'firebase-admin/auth'
import { getFirestore } from 'firebase-admin/firestore'

if (!getApps().length) {
  const serviceAccount = process.env.FIREBASE_SERVICE_ACCOUNT
  if (serviceAccount) {
    initializeApp({ credential: cert(JSON.parse(serviceAccount)) })
  } else if (process.env.FIRESTORE_EMULATOR_HOST) {
    initializeApp({ projectId: 'demo-sportify' })
  } else {
    // Meglio fallire subito e in modo esplicito che operare senza credenziali.
    throw new Error('FIREBASE_SERVICE_ACCOUNT non impostata: configura il secret su Netlify')
  }
}

/** L'Admin SDK bypassa le regole Firestore: le `lire` sono scrivibili solo da qui. */
export const db = getFirestore()
export const auth = getAuth()
