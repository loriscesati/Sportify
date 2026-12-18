/**
 * Ispezione read-only dei dati live (progetto incredibapp):
 * crea un utente usa-e-getta, legge `matches` e `banco/stats`,
 * stampa la distribuzione dei campi e pulisce.
 * Uso: npx tsx scripts/inspect-live.mts
 */
import { initializeApp, deleteApp } from 'firebase/app'
import {
  createUserWithEmailAndPassword,
  getAuth,
  deleteUser,
  signInWithEmailAndPassword,
  signOut,
} from 'firebase/auth'
import { doc, getDoc, getDocs, getFirestore, collection } from 'firebase/firestore'
import { auth, db } from '../src/lib/firebase'

const PASS = 'InspectLive!2026'

async function main() {
  const app = initializeApp(
    {
      apiKey: 'AIzaSyBVTDpS8NJLNxYiAJEqxJ9kSsTV65q0hVI',
      authDomain: 'incredibapp.firebaseapp.com',
      projectId: 'incredibapp',
      storageBucket: 'incredibapp.firebasestorage.app',
      messagingSenderId: '314780501932',
      appId: '1:314780501932:web:0b60d1ba7dde0364771c09',
    },
    `inspect-${Date.now()}`,
  )
  const a = getAuth(app)
  const email = `sportify.inspect.${Date.now()}@example.com`
  await createUserWithEmailAndPassword(a, email, PASS)

  // Leggo con l'istanza globale (già autenticata dal createUser? no:
  // mi loggo sulla istanza globale).
  await signInWithEmailAndPassword(auth, email, PASS)

  const snap = await getDocs(collection(db, 'matches'))
  const types: Record<string, number> = {}
  const winnerFields: Record<string, number> = {}
  const sports: Record<string, number> = {}
  let teamSample: Record<string, unknown> | null = null
  for (const d of snap.docs) {
    const m = d.data() as Record<string, unknown>
    const t = String(m.type ?? '(assente)')
    types[t] = (types[t] ?? 0) + 1
    const wf = m.winner !== undefined ? 'winner' : m.winnerId !== undefined ? 'winnerId' : '(nessuno)'
    winnerFields[wf] = (winnerFields[wf] ?? 0) + 1
    const s = String(m.sport ?? '(assente)')
    sports[s] = (sports[s] ?? 0) + 1
    if (!teamSample && Array.isArray(m.team1)) teamSample = m
  }
  console.log('TOTALE MATCH:', snap.size)
  console.log('type:', JSON.stringify(types))
  console.log('campo vincitore:', JSON.stringify(winnerFields))
  console.log('sport:', JSON.stringify(sports))
  console.log('sample 1v1:', JSON.stringify(teamSample, null, 1)?.slice(0, 800))

  const betsSnap = await getDocs(collection(db, 'bets'))
  console.log('\nTOTALE SCOMMESSE:', betsSnap.size)
  let betSample: Record<string, unknown> | null = null
  const statuses: Record<string, number> = {}
  for (const d of betsSnap.docs) {
    const b = d.data() as Record<string, unknown>
    const st = String(b.status ?? '(assente)')
    statuses[st] = (statuses[st] ?? 0) + 1
    if (!betSample) betSample = { id: d.id, ...b }
  }
  console.log('status:', JSON.stringify(statuses))
  console.log('sample bet:', JSON.stringify(betSample, null, 1)?.slice(0, 900))

  const banco = await getDoc(doc(db, 'banco', 'stats'))
  console.log('\nbanco/stats:', JSON.stringify(banco.data(), null, 1))

  // Pulizia
  await signInWithEmailAndPassword(a, email, PASS)
  await deleteUser(a.currentUser!)
  await deleteApp(app)
  await signOut(auth)
  console.log('\n cleanup ok')
}

main().catch((e) => {
  console.error('INSPEZIONE FALLITA:', e)
  process.exit(1)
})
