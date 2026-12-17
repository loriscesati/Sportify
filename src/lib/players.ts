import {
  createUserWithEmailAndPassword,
  signInWithEmailAndPassword,
  signOut,
} from 'firebase/auth'
import {
  collection,
  doc,
  getDoc,
  getDocs,
  limit,
  query,
  serverTimestamp,
  setDoc,
  where,
} from 'firebase/firestore'
import { auth, db } from './firebase'

export const INITIAL_LIRE = 1936 // 1 € = 1.936 Lire
export const DEFAULT_ELO = 500

export interface Player {
  id: string
  nome: string
  cognome: string
  mail: string
  lire: number
  general_elo: number
  total_games_played: number
  [key: string]: unknown
}

/**
 * Registra un nuovo utente: crea l'account Auth e il documento
 * `players/{uid}` compatibile con lo schema della vecchia app.
 */
export async function registerPlayer(
  email: string,
  password: string,
  nome: string,
  cognome: string,
): Promise<string> {
  // Verifichiamo prima che nessun giocatore esista già con questa email,
  // per non lasciare account Auth orfani in caso di doppio registro.
  const existing = await getDocs(
    query(collection(db, 'players'), where('mail', '==', email.trim()), limit(1)),
  )
  if (!existing.empty) {
    throw new Error(
      'Esiste già un giocatore con questa email. Prova ad accedere invece di registrarti.',
    )
  }

  const cred = await createUserWithEmailAndPassword(auth, email.trim(), password)
  const uid = cred.user.uid

  await setDoc(doc(db, 'players', uid), {
    nome: nome.trim(),
    cognome: cognome.trim(),
    mail: email.trim(),
    lire: INITIAL_LIRE,
    general_elo: DEFAULT_ELO,
    total_games_played: 0,
    sport_details: {},
    created_at: serverTimestamp(),
  })

  return uid
}

/** Login con email e password. */
export async function loginPlayer(email: string, password: string) {
  const cred = await signInWithEmailAndPassword(auth, email.trim(), password)
  return cred.user.uid
}

/** Logout. */
export function logoutPlayer() {
  return signOut(auth)
}

/** Carica il documento giocatore (crea un doc minimale se manca). */
export async function fetchPlayer(uid: string): Promise<Player> {
  const snap = await getDoc(doc(db, 'players', uid))
  if (snap.exists()) {
    return { id: snap.id, ...(snap.data() as Omit<Player, 'id'>) } as Player
  }
  // Utente Auth senza documento (caso limite): creiamone uno minimale.
  const email = auth.currentUser?.email ?? ''
  const [nome = '', cognome = ''] = email.split('@')[0].split('.')
  const fresh: Player = {
    id: uid,
    nome,
    cognome,
    mail: email,
    lire: INITIAL_LIRE,
    general_elo: DEFAULT_ELO,
    total_games_played: 0,
  }
  await setDoc(doc(db, 'players', uid), { ...fresh, created_at: serverTimestamp() })
  return fresh
}
