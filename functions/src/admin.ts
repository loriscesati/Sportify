/** Inizializzazione Admin SDK (bypassa le regole Firestore: le `lire`
 *  sono scrivibili solo da qui). */
import { initializeApp } from 'firebase-admin/app'
import { getFirestore } from 'firebase-admin/firestore'

initializeApp()

export const db = getFirestore()
