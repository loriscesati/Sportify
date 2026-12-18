import { initializeApp } from 'firebase/app'
import { getAuth } from 'firebase/auth'
import { getFirestore } from 'firebase/firestore'
import { getFunctions } from 'firebase/functions'

// Config web del progetto Firebase "incredibapp" (dalla vecchia app Flutter).
// L'apiKey web è sicura côté client; la sicurezza è nelle regole Firestore/Auth.
const firebaseConfig = {
  apiKey: 'AIzaSyBVTDpS8NJLNxYiAJEqxJ9kSsTV65q0hVI',
  authDomain: 'incredibapp.firebaseapp.com',
  projectId: 'incredibapp',
  storageBucket: 'incredibapp.firebasestorage.app',
  messagingSenderId: '314780501932',
  appId: '1:314780501932:web:0b60d1ba7dde0364771c09',
}

const app = initializeApp(firebaseConfig)

export const auth = getAuth(app)
export const db = getFirestore(app)
export const functions = getFunctions(app)