/**
 * Smoke test Fase 1 su Firebase live (progetto incredibapp).
 * Crea 3 utenti di test + 2 sport, registra una partita 1v1 e una FFA,
 * verifica ELO e documenti, poi pulisce (sport + account Auth).
 *
 * NB: con le regole di sicurezza, i client NON possono cancellare
 * `players` né `matches`: alla fine lo script stampa gli ID dei documenti
 * di test da rimuovere manualmente dalla Console.
 *
 * Uso: npx tsx scripts/smoke-fase1.mts
 */
import { initializeApp, deleteApp } from 'firebase/app'
import {
  createUserWithEmailAndPassword,
  getAuth,
  signInWithEmailAndPassword,
  deleteUser,
} from 'firebase/auth'
import {
  doc,
  getDoc,
  getFirestore,
  serverTimestamp,
  setDoc,
  writeBatch,
} from 'firebase/firestore'
import { signInWithEmailAndPassword as signIn, signOut } from 'firebase/auth'
import { auth, db } from '../src/lib/firebase'
import { createSport, fetchSports } from '../src/lib/sports'
import { recordMatch, fetchMatches } from '../src/lib/matches'

const PASS = 'SmokeFase1!2026'
const SPORT_NAME = 'Smoke Sport Test F1'
const created = { uids: [] as string[], sports: [] as string[], matches: [] as string[] }
const emails: Record<string, string> = {}

/** Crea utente Auth + documento player nei parametri esatti delle regole. */
async function makeUser(nome: string, cognome: string) {
  const app = initializeApp(
    {
      apiKey: 'AIzaSyBVTDpS8NJLNxYiAJEqxJ9kSsTV65q0hVI',
      authDomain: 'incredibapp.firebaseapp.com',
      projectId: 'incredibapp',
      storageBucket: 'incredibapp.firebasestorage.app',
      messagingSenderId: '314780501932',
      appId: '1:314780501932:web:0b60d1ba7dde0364771c09',
    },
    `smoke-${nome}-${Date.now()}-${Math.random()}`,
  )
  const a = getAuth(app)
  // Firestore legato alla app dell'utente: le regole richiedono che il
  // documento player sia scritto dal proprietario autenticato.
  const fdb = getFirestore(app)
  const email = `sportify.smoke.${nome.toLowerCase()}.${Date.now()}@example.com`
  const cred = await createUserWithEmailAndPassword(a, email, PASS)
  created.uids.push(cred.user.uid)
  emails[cred.user.uid] = email
  // createUserWithEmailAndPassword lascia l'utente già loggato su `a`.
  await setDoc(doc(fdb, 'players', cred.user.uid), {
    nome,
    cognome,
    mail: email,
    lire: 1936,
    general_elo: 500,
    total_games_played: 0,
    sport_details: {},
    created_at: serverTimestamp(),
  })
  return { uid: cred.user.uid, email, app, a }
}

function assert(cond: unknown, msg: string) {
  if (!cond) throw new Error('ASSERT FALLITO: ' + msg)
  console.log('  ✓', msg)
}

async function main() {
  console.log('1. Creazione utenti di test…')
  const uA = await makeUser('Smoke', 'A')
  const uB = await makeUser('Smoke', 'B')
  console.log('   uid A:', uA.uid, '| uid B:', uB.uid)

  // Le regole richiedono un utente autenticato: mi registro globalmente come A.
  await signIn(auth, uA.email, PASS)
  console.log('   (autenticato come A sull\'istanza SDK globale)')

  console.log('2. Creazione sport di test (1v1, simple)…')
  const sportId = await createSport({
    name: SPORT_NAME,
    eloType: 'oneVsOne',
    scoreType: 'simple',
    creatorUid: uA.uid,
  })
  created.sports.push(sportId)
  const sport = (await fetchSports()).find((s) => s.id === sportId)!
  assert(sport.name === SPORT_NAME, 'sport creato e riletto')

  console.log('3. Partita 1v1 (A batte B 3-1)…')
  const r1 = await recordMatch(
    { sport, playerIds: [uA.uid, uB.uid], result: { kind: 'scores', scores: [3, 1] } },
    uA.uid,
  )
  created.matches.push(r1.matchId)
  assert(r1.eloChanges[uA.uid] === 16, 'A +16')
  assert(r1.eloChanges[uB.uid] === -16, 'B -16')

  const pA = await getDoc(doc(db, 'players', uA.uid))
  const sdA = (
    pA.data()!.sport_details as Record<
      string,
      { punteggio: number; games_played: number; elo_history: Record<string, number> }
    >
  )[SPORT_NAME.toLowerCase()]
  assert(sdA.punteggio === 516, 'A punteggio sport = 516')
  assert(sdA.games_played === 1, 'A games_played = 1')
  assert(Object.keys(sdA.elo_history).length === 1, 'A storico ELO aggiornato')
  assert(pA.data()!.general_elo === 516, 'A ELO generale = 516 (un solo sport)')
  assert(pA.data()!.lire === 1936, 'A lire intatte (1936)')

  const matchSnap = await getDoc(doc(db, 'matches', r1.matchId))
  const m1 = matchSnap.data()!
  assert(m1.type === 'oneVsOne', 'doc partita: type oneVsOne')
  assert(m1.winnerId === 'Team1' && m1.scoreA === 3 && m1.scoreB === 1, 'doc partita: winnerId/score')
  assert(m1.sport === SPORT_NAME.toLowerCase(), 'doc partita: sport = nome minuscolo')
  assert(m1.creator === uA.uid, 'doc partita: creator presente')

  console.log('4. Partita FFA 3 giocatori a vincitore unico…')
  const uC = await makeUser('Smoke', 'C')
  const ffaId = await createSport({
    name: SPORT_NAME + ' Ffa',
    eloType: 'freeForAll',
    scoreType: 'winnerTakesAll',
    creatorUid: uA.uid,
  })
  created.sports.push(ffaId)
  const ffa = (await fetchSports()).find((s) => s.id === ffaId)!
  const r2 = await recordMatch(
    { sport: ffa, playerIds: [uA.uid, uB.uid, uC.uid], result: { kind: 'winner', winnerIndex: 2 } },
    uA.uid,
  )
  created.matches.push(r2.matchId)
  const sum = Object.values(r2.eloChanges).reduce((a, b) => a + b, 0)
  assert(sum === 0, `FFA zero-sum (somma delta = ${sum})`)
  assert(r2.eloChanges[uC.uid] > 0, 'FFA: vincitore guadagna')
  assert(r2.eloChanges[uA.uid] < 0 && r2.eloChanges[uB.uid] < 0, 'FFA: perdenti perdono')

  console.log('5. Fetch storico (orderBy date)…')
  const all = await fetchMatches()
  assert(all.length >= 2, `storico leggibile (${all.length} partite live)`)

  console.log('6. Pulizia…')
  // Sport: cancellabili dal creatore (autorizzato dalle regole).
  const sportBatch = writeBatch(db)
  for (const id of created.sports) sportBatch.delete(doc(db, 'sports', id))
  await sportBatch.commit()
  console.log('   ✓ sport eliminati')

  // Players e matches: le regole vietano la cancellazione dai client.
  // Provo comunque (best effort) e stampo gli ID per la Console.
  try {
    const b = writeBatch(db)
    for (const id of created.matches) b.delete(doc(db, 'matches', id))
    for (const uid of created.uids) b.delete(doc(db, 'players', uid))
    await b.commit()
    console.log('   ✓ documenti eliminati')
  } catch {
    console.log('   ⚠ rules: delete vietato ai client. Da cancellare a mano:')
    console.log('     matches/', created.matches.join(', matches/'))
    console.log('     players/', created.uids.join(', players/'))
  }

  for (const u of [uA, uB, uC]) {
    await signIn(u.a, u.email, PASS)
    await deleteUser(u.a.currentUser!)
    await deleteApp(u.app)
  }
  await signOut(auth)
  console.log('   ✓ account Auth eliminati')
  console.log('\nSMOKE FASE 1: TUTTO OK ✅')
}

main().catch(async (e) => {
  console.error('SMOKE TEST FALLITO:', e.message)
  try {
    const b = writeBatch(db)
    for (const id of created.sports) b.delete(doc(db, 'sports', id))
    await b.commit()
    console.log('Cleanup sport eseguito.')
  } catch {}
  if (created.uids.length) console.log('players di test:', created.uids.join(', '))
  if (created.matches.length) console.log('matches di test:', created.matches.join(', '))
  process.exit(1)
})
