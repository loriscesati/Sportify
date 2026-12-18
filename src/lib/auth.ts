import {
  createUserWithEmailAndPassword,
  deleteUser,
  signInWithEmailAndPassword,
  signOut,
} from 'firebase/auth'
import { doc, serverTimestamp, setDoc } from 'firebase/firestore'
import { auth, db } from './firebase'
import { DEFAULT_ELO, INITIAL_LIRE } from './types'

/**
 * Traduce gli errori di Firebase Auth in messaggi Italiani.
 * Vive qui (e non nelle pagine) per essere riusato da tutti i form.
 */
export function authErrorMessage(err: unknown): string {
  const code = (err as { code?: string })?.code ?? ''
  switch (code) {
    case 'auth/invalid-email':
      return 'Indirizzo email non valido.'
    case 'auth/user-disabled':
      return 'Questo account è stato disabilitato.'
    case 'auth/user-not-found':
    case 'auth/wrong-password':
    case 'auth/invalid-credential':
      return 'Email o password errati.'
    case 'auth/email-already-in-use':
      return 'Email già registrata. Prova ad accedere.'
    case 'auth/weak-password':
      return 'Password troppo debole (minimo 6 caratteri).'
    case 'auth/too-many-requests':
      return 'Troppi tentativi. Riprova più tardi.'
    case 'auth/network-request-failed':
      return 'Errore di rete. Controlla la connessione.'
    default:
      return err instanceof Error ? err.message : 'Errore inatteso. Riprova.'
  }
}

/**
 * Registra un nuovo utente: crea l'account Auth e il documento
 * `players/{uid}` con i valori iniziali imposti dalle regole Firestore
 * (lire, ELO e statistiche congelate al momento del create).
 *
 * Non eseguiamo un pre-check della email sull'email già registrata:
 * le query di verifica permettono l'enumerazione degli account.
 * Ci limitiamo a gestire `auth/email-already-in-use` con un messaggio
 * gentile; se il documento non viene creato, eliminiamo l'account
 * Auth orfano.
 */
export async function registerPlayer(
  email: string,
  password: string,
  nome: string,
  cognome: string,
): Promise<string> {
  const mail = email.trim().toLowerCase()

  const cred = await createUserWithEmailAndPassword(auth, mail, password)
  const uid = cred.user.uid

  try {
    await setDoc(doc(db, 'players', uid), {
      nome: nome.trim(),
      cognome: cognome.trim(),
      mail,
      lire: INITIAL_LIRE,
      general_elo: DEFAULT_ELO,
      total_games_played: 0,
      sport_details: {},
      created_at: serverTimestamp(),
    })
  } catch (err) {
    // Documento non creato: rimuoviamo l'account Auth per non
    // lasciare account orfani (l'utente può riprovare a registrarsi).
    await deleteUser(cred.user).catch(() => {
      /* se la rimozione fallì, l'utente resta autenticato ma senza profilo */
    })
    throw err
  }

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
