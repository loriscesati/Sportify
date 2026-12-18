import { initializeApp } from 'firebase/app'
import { connectAuthEmulator, getAuth } from 'firebase/auth'
import { connectFirestoreEmulator, getFirestore } from 'firebase/firestore'
import { getFunctions } from 'firebase/functions'

// Test di integrazione: con VITE_EMULATORS=true (set da
// scripts/test-emulators.mjs / vitest.emulator.config.ts) il client SDK si
// collega agli emulator locali invece che alla produzione. In build di
// produzione la flag non è definita: il branch è dead code ed eliminato.
//
// ATTENZIONE: l'emulator Firestore isola i dati PER projectId. Il client DEVE
// usare lo STESSO projectId dell'Admin SDK dei test (helpers.ts),
// altrimenti legge/scrive su un "database" diverso da quello seminato.
const useEmulators = import.meta.env.VITE_EMULATORS === 'true'

// Config web del progetto Firebase "incredibapp" (dalla vecchia app Flutter).
// L'apiKey web è sicura côté client; la sicurezza è nelle regole Firestore/Auth.
const firebaseConfig = {
  apiKey: 'AIzaSyBVTDpS8NJLNxYiAJEqxJ9kSsTV65q0hVI',
  authDomain: 'incredibapp.firebaseapp.com',
  projectId: useEmulators
    ? import.meta.env.VITE_EMULATOR_PROJECT_ID ?? 'demo-sportify'
    : 'incredibapp',
  storageBucket: 'incredibapp.firebasestorage.app',
  messagingSenderId: '314780501932',
  appId: '1:314780501932:web:0b60d1ba7dde0364771c09',
}

const app = initializeApp(firebaseConfig)

export const auth = getAuth(app)
export const db = getFirestore(app)
export const functions = getFunctions(app)

if (useEmulators) {
  connectAuthEmulator(auth, 'http://127.0.0.1:9099', { disableWarnings: true })
  connectFirestoreEmulator(db, '127.0.0.1', 8080)
}