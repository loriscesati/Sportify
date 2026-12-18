/**
 * Audit READ-ONLY dei dati live (progetto `incredibapp`) da eseguire PRIMA
 * del deploy della Fase A (roadmap). Non scrive nulla su Firestore: crea un
 * utente Auth usa-e-getta (necessario per superare le regole di lettura),
 * legge tutte le collezioni, stampe il report e cancella l'utente.
 *
 * Uso:  node scripts/audit.mts
 *
 * I controlli sono "consapevoli del legacy": i dati della VecchiaApp hanno
 * semantica ELO non documentata, quindi le incongruenze sono segnalate come
 * WARN (da valutare), non come errori bloqueanti. ERROR = problemi che
 * richiedono azione prima/dopo il deploy.
 */
import { initializeApp } from 'firebase/app'
import {
  createUserWithEmailAndPassword,
  deleteUser,
  getAuth,
  signInWithEmailAndPassword,
  signOut,
} from 'firebase/auth'
import { collection, doc, getDoc, getDocs, getFirestore } from 'firebase/firestore'

const PASS = 'SportifyAudit!2026'
const app = initializeApp(
  {
    apiKey: 'AIzaSyBVTDpS8NJLNxYiAJEqxJ9kSsTV65q0hVI',
    authDomain: 'incredibapp.firebaseapp.com',
    projectId: 'incredibapp',
    storageBucket: 'incredibapp.firebasestorage.app',
    messagingSenderId: '314780501932',
    appId: '1:314780501932:web:0b60d1ba7dde0364771c09',
  },
  `audit-${Date.now()}`,
)
const auth = getAuth(app)
const db = getFirestore(app)

const errors: string[] = []
const warns: string[] = []
const info: string[] = []
const err = (s: string) => errors.push(s)
const warn = (s: string) => warns.push(s)
const ok = (s: string) => info.push(s)

type Rec = Record<string, any>

function sportKey(name: unknown): string {
  return typeof name === 'string' ? name.trim().toLowerCase() : ''
}

function teamKey(t: unknown): string {
  return Array.isArray(t) ? [...t].sort().join('|') : '(assente)'
}

async function main() {
  // ---- utente usa-e-getta (le regole richiedono un autenticato) ----
  const email = `sportify.audit.${Date.now()}@example.com`
  const cred = await createUserWithEmailAndPassword(auth, email, PASS)
  const uid = cred.user.uid

  try {
    const [playersSnap, matchesSnap, betsSnap, sportsSnap, bancoSnap] = await Promise.all([
      getDocs(collection(db, 'players')),
      getDocs(collection(db, 'matches')),
      getDocs(collection(db, 'bets')),
      getDocs(collection(db, 'sports')),
      getDoc(doc(db, 'banco', 'stats')),
    ])

    const players = new Map<string, Rec>()
    for (const d of playersSnap.docs) players.set(d.id, d.data())
    const matches = [...matchesSnap.docs].map((d) => ({ id: d.id, ...d.data() }))
    const bets = [...betsSnap.docs].map((d) => ({ id: d.id, ...d.data() }))
    const sports = [...sportsSnap.docs].map((d) => ({ id: d.id, ...d.data() }))

    ok(`players: ${players.size} | matches: ${matches.length} | bets: ${bets.length} | sports: ${sports.length}`)

    // =========================================================================
    // 1. Economia giocatori: lire
    // =========================================================================
    for (const [pid, p] of players) {
      const nome = `${p.nome ?? '?'} ${p.cognome ?? '?'}`
      if (typeof p.lire !== 'number') err(`players/${pid} (${nome}): campo 'lire' mancante o non numerico (${JSON.stringify(p.lire)})`)
      else {
        if (!Number.isInteger(p.lire)) warn(`players/${pid} (${nome}): lire non intero: ${p.lire}`)
        if (p.lire < 0) err(`players/${pid} (${nome}): lire NEGATIVE: ${p.lire}`)
      }
      if (typeof p.mail !== 'string' || !p.mail.includes('@')) warn(`players/${pid} (${nome}): mail assente/non valida`)
    }

    // =========================================================================
    // 2. ELO: coerenza interna
    // =========================================================================
    // 2a. general_elo ≈ media degli ELO di sport (rotondato)
    for (const [pid, p] of players) {
      const details = (p.sport_details ?? {}) as Rec
      const ratings = Object.values(details)
        .map((sd: Rec) => sd?.punteggio)
        .filter((n: unknown): n is number => typeof n === 'number')
      if (ratings.length === 0) continue
      const media = Math.round(ratings.reduce((a: number, b: number) => a + b, 0) / ratings.length)
      const gen = p.general_elo
      if (typeof gen !== 'number') warn(`players/${pid}: general_elo mancante ma ha sport con ELO`)
      else if (Math.abs(gen - media) > 1)
        warn(`players/${pid}: general_elo=${gen} ma media sport=${media} (Δ${gen - media})`)
    }

    // 2b. Partite: eloChanges zero-sum e coerenza segno vincitori/sconfitti
    const playersInMatches = new Set<string>()
    for (const m of matches) {
      for (const pid of m.players ?? []) playersInMatches.add(pid)
      const deltas = (m.eloChanges ?? null) as Rec | null
      if (!deltas) {
        warn(`matches/${m.id}: manca eloChanges (legacy?) — sport=${m.sport}`)
        continue
      }
      const sum = Object.values(deltas).reduce((a: number, b: any) => a + (Number(b) || 0), 0)
      if (Math.abs(sum) > 0.01)
        err(
          `matches/${m.id}: eloChanges non zero-sum (somma=${sum}) sport=${m.sport} — ` +
            `deltas=${JSON.stringify(deltas)} winnerIds=${JSON.stringify(m.winnerIds ?? [])} players=${JSON.stringify(m.players ?? [])}`,
        )
      const winners = new Set<string>(m.winnerIds ?? [])
      const losers = new Set<string>(m.losers ?? [])
      for (const [pid, d] of Object.entries(deltas)) {
        const dv = Number(d) || 0
        if (winners.has(pid) && dv < -0.01) warn(`matches/${m.id}: vincitore ${pid} con delta negativo (${dv})`)
        if (losers.has(pid) && dv > 0.01) warn(`matches/${m.id}: perdente ${pid} con delta positivo (${dv})`)
      }
      // 2c. partecipanti esistenti
      for (const pid of m.players ?? []) {
        if (!players.has(pid)) err(`matches/${m.id}: partecipante ${pid} NON esiste in players`)
      }
      // 2d. last_match_id dei giocatori puntale a una partita esistente
    }
    const matchIds = new Set(matches.map((m) => m.id))
    for (const [pid, p] of players) {
      if (p.last_match_id && !matchIds.has(p.last_match_id))
        err(`players/${pid}: last_match_id=${p.last_match_id} punta a una partita inesistente`)
    }

    // =========================================================================
    // 3. Scommesse: orphan, status, pending liquidabili
    // =========================================================================
    const sportKeys = new Set(sports.map((s) => sportKey(s.name)))
    // Partite chiuse (vincitore definito) per sport, per trovare pending liquidabili.
    const closedBySport = new Map<string, Rec[]>()
    for (const m of matches) {
      if (m.winnerId !== 'Team1' && m.winnerId !== 'Team2') continue
      const arr = closedBySport.get(m.sport) ?? []
      arr.push(m)
      closedBySport.set(m.sport, arr)
    }

    for (const b of bets) {
      const where = `bets/${b.id} (${b.sport ?? '?'})`
      // 3a. status valido
      if (!['pending', 'won', 'lost'].includes(b.status))
        err(`${where}: status non valido: ${JSON.stringify(b.status)}`)
      // 3b. orphan: giocatori inesistenti
      const allUids = [...(b.team1 ?? []), ...(b.team2 ?? [])]
      for (const u of allUids) {
        if (!players.has(u)) err(`${where}: uid ${u} NON esiste in players (bet orfano)`)
      }
      if (b.playerId && !players.has(b.playerId))
        err(`${where}: playerId ${b.playerId} NON esiste in players`)
      // 3c. sport sconosciuto
      if (!sportKeys.has(sportKey(b.sport)) && b.sport)
        warn(`${where}: sport "${b.sport}" non tra gli sports registrati`)
      // 3d. importi
      if (typeof b.betAmount !== 'number' || !Number.isInteger(b.betAmount) || b.betAmount <= 0)
        warn(`${where}: betAmount sospetto: ${JSON.stringify(b.betAmount)}`)
      // 3e. pending con partita chiusa corrispondente (anche invertita) => da liquidare
      if (b.status === 'pending') {
        const k1 = teamKey(b.team1)
        const k2 = teamKey(b.team2)
        const cand = (closedBySport.get(b.sport) ?? []).filter(
          (m) =>
            (teamKey(m.team1) === k1 && teamKey(m.team2) === k2) ||
            (teamKey(m.team1) === k2 && teamKey(m.team2) === k1),
        )
        if (cand.length > 0)
          warn(
            `${where}: PENDING con ${cand.length} partita/e chiusa/e corrispondente/i (da liquidare: ${cand
              .map((m) => m.id)
              .join(', ')}) — team1=[${(b.team1 ?? []).join(',')}] team2=[${(b.team2 ?? []).join(',')}]`,
          )
        else info.push(`${where}: pending senza corrispondenze (normale finché non si gioca)`)
      }
    }

    // =========================================================================
    // 4. Banco: stats ricalcolate dalle scommesse risolte
    // =========================================================================
    const banco = (bancoSnap.data() ?? {}) as Rec
    let resolved = 0
    let imported = 0
    let gain = 0
    let vinte = 0
    let perse = 0
    for (const b of bets) {
      if (b.status !== 'won' && b.status !== 'lost') continue
      resolved++
      const stake = Number(b.betAmount) || 0
      const odds = Number(b.odds) || 0
      const payout = b.status === 'won' ? Math.floor(stake * odds) : 0
      imported += stake
      gain += stake - payout
      if (b.status === 'won') vinte++
      else perse++
    }
    const checks: Array<[string, unknown, number]> = [
      ['TotalScommesseRisolte', banco.TotalScommesseRisolte, resolved],
      ['ImportoTotaleScommesso', banco.ImportoTotaleScommesso, imported],
      ['Guadagno', banco.Guadagno, gain],
      ['ScommesseVinte', banco.ScommesseVinte, vinte],
      ['ScommessePerse', banco.ScommessePerse, perse],
    ]
    for (const [campo, stored, computed] of checks) {
      if (typeof stored !== 'number') warn(`banco/stats: campo "${campo}" assente (legacy?)`)
      else if (stored !== computed)
        warn(`banco/stats.${campo}=${stored} ma ricalcolo dalle bets = ${computed} (disallineamento legacy atteso se la vecchia app ha liquidato senza stats)`)
      else ok(`banco/stats.${campo}=${computed} ✓ coerente`)
    }
    if (typeof banco.MediaGuadagno === 'number')
      info.push(`banco/stats.MediaGuadagno=${banco.MediaGuadagno} (media mobile, non verificabile ex post)`)

    // =========================================================================
    // 5. Sports senza partite
    // =========================================================================
    const matchesPerSport = new Map<string, number>()
    for (const m of matches)
      matchesPerSport.set(m.sport, (matchesPerSport.get(m.sport) ?? 0) + 1)
    for (const s of sports) {
      const k = sportKey(s.name)
      const n = matchesPerSport.get(k) ?? 0
      if (n === 0) info.push(`sport senza partite: "${s.name}" (id ${s.id})`)
    }
    // Partite con sport non registrato
    for (const [k, n] of matchesPerSport) {
      if (!sportKeys.has(k)) warn(`${n} partite con sport key "${k}" non tra gli sports registrati`)
    }

    // =========================================================================
    // Riepilogo
    // =========================================================================
    console.log('\n================ AUDIT SPORTIFY (live, read-only) ================\n')
    for (const l of info) console.log('ℹ ', l)
    console.log()
    for (const l of warns) console.log('⚠ ', l)
    console.log()
    if (errors.length === 0) console.log('✅ NESSUN ERRORE BLOCCANTE')
    else for (const l of errors) console.log('❌', l)
    console.log(`\nRiepilogo: ${errors.length} errori, ${warns.length} warn, ${info.length} info`)
    console.log('====================================================================\n')
  } finally {
    // Pulizia utente usa-e-getta (deleteUser richiede re-authenticazione).
    try {
      await signInWithEmailAndPassword(auth, email, PASS)
      if (auth.currentUser?.uid === uid) await deleteUser(auth.currentUser)
      await signOut(auth)
      console.log('cleanup utente audit: ok')
    } catch (e) {
      console.error('ATTENZIONE: cleanup utente fallita, rimuovi a mano:', email, e)
    }
  }
}

main().catch((e) => {
  console.error('AUDIT FALLITO:', e)
  process.exit(1)
})