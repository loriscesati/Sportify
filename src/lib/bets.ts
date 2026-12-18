/**
 * Scommesse (Fase 2).
 *
 * Le scommesse si PIAZZANO solo via callable `placeBet` (le regole
 * Firestore bloccano le scritture client su `bets` e `players.lire`).
 * Il client ricalcola le quote in ANTICIPATA con lo stesso modulo puro
 * (`odds.ts`) usato dalla function: l'anteprima è solo indicativa, la
 * quota vera è quella ricalcolata server-side.
 */
import {
  collection,
  doc,
  getDoc,
  getDocs,
  limit as fsLimit,
  orderBy,
  query,
  where,
} from 'firebase/firestore'
import { httpsCallable } from 'firebase/functions'
import { db, functions } from './firebase'
import { computeOdds, normalizeOddsConfig, type OddsMatch } from './odds'
import { sportKey, type Player, type Sport } from './types'

/** Schema documento `bets/{id}` (compatibile con i bet legacy). */
export interface Bet {
  id: string
  playerId: string
  sport: string
  sportTitle?: string
  team1: string[]
  team2: string[]
  team1DisplayName?: string
  team2DisplayName?: string
  predictedWinner: 'Team1' | 'Team2'
  betAmount: number
  odds: number
  betType: 'winner'
  potentialWin: number
  status: 'pending' | 'won' | 'lost'
  /** ISO-8601 stringa (ordinamento lessicografico = cronologico). */
  date: string
  settledAt?: { toDate?: () => Date }
}

/** Esito del callable `placeBet`. */
export interface PlaceBetResult {
  betId: string
  odds: { team1: number; team2: number }
  potentialWin: number
  lireBalance: number
}

export interface PlaceBetInput {
  sport: Sport
  team1: string[]
  team2: string[]
  predictedWinner: 'Team1' | 'Team2'
  betAmount: number
}

const placeBetFn = httpsCallable<
  { sport: string; team1: string[]; team2: string[]; predictedWinner: 'Team1' | 'Team2'; betAmount: number },
  PlaceBetResult
>(functions, 'placeBet')

/** Piazza la scommessa (ricalcolo quote + addebito atomico lato server). */
export async function placeBet(input: PlaceBetInput): Promise<PlaceBetResult> {
  const res = await placeBetFn({
    sport: sportKey(input.sport.name),
    team1: input.team1,
    team2: input.team2,
    predictedWinner: input.predictedWinner,
    betAmount: input.betAmount,
  })
  return res.data
}

function mapBet(d: { id: string; data: () => Record<string, unknown> }): Bet {
  const data = d.data()
  return {
    id: d.id,
    playerId: (data.playerId as string) ?? '',
    sport: (data.sport as string) ?? '',
    sportTitle: data.sportTitle as string | undefined,
    team1: (data.team1 as string[]) ?? [],
    team2: (data.team2 as string[]) ?? [],
    team1DisplayName: data.team1DisplayName as string | undefined,
    team2DisplayName: data.team2DisplayName as string | undefined,
    predictedWinner: (data.predictedWinner as Bet['predictedWinner']) ?? 'Team1',
    betAmount: (data.betAmount as number) ?? 0,
    odds: (data.odds as number) ?? 0,
    betType: (data.betType as Bet['betType']) ?? 'winner',
    potentialWin: (data.potentialWin as number) ?? 0,
    status: (data.status as Bet['status']) ?? 'pending',
    date: (data.date as string) ?? '',
    settledAt: data.settledAt as Bet['settledAt'],
  }
}

/** Le mie scommesse, dalla più recente (data ISO → ordine lessicografico). */
export async function fetchMyBets(uid: string): Promise<Bet[]> {
  const snap = await getDocs(
    query(collection(db, 'bets'), where('playerId', '==', uid), orderBy('date', 'desc')),
  )
  return snap.docs.map(mapBet)
}

/** Ultime scommesse di tutti (per la pagina Scommesse). */
export async function fetchRecentBets(max = 50): Promise<Bet[]> {
  const snap = await getDocs(
    query(collection(db, 'bets'), orderBy('date', 'desc'), fsLimit(max)),
  )
  return snap.docs.map(mapBet)
}

// ---------------------------------------------------------------------------
// Anteprima quote (client-side, stesso modulo puro delle Cloud Functions)
// ---------------------------------------------------------------------------

/**
 * Carica tutto ciò che serve alle quote per uno sport: config `banco/stats`,
 * partite dello sport e (i giocatori li fornisce il chiamante). Restituisce
 * la funzione di preview da invocare a squadre scelte.
 */
export async function loadOddsContext(sport: Sport): Promise<{
  preview: (team1: Player[], team2: Player[]) => ReturnType<typeof computeOdds>
}> {
  const key = sportKey(sport.name)
  const [statsSnap, matchesSnap] = await Promise.all([
    getDoc(doc(db, 'banco', 'stats')),
    getDocs(query(collection(db, 'matches'), where('sport', '==', key))),
  ])
  const config = normalizeOddsConfig(statsSnap.exists() ? statsSnap.data() : null)
  const matches: OddsMatch[] = matchesSnap.docs.map((d) => {
    const m = d.data() as Record<string, unknown>
    const ts = m.date as { toDate?: () => Date } | undefined
    return {
      sport: m.sport as string | undefined,
      type: m.type as string | undefined,
      team1: m.team1 as string[] | undefined,
      team2: m.team2 as string[] | undefined,
      winnerId: m.winnerId as string | undefined,
      dateMs: ts?.toDate ? ts.toDate().getTime() : undefined,
    }
  })

  const preview = (team1: Player[], team2: Player[]) =>
    computeOdds({
      sport: key,
      team1: team1.map((p) => ({
        id: p.id,
        sport_details: p.sport_details as Record<string, unknown> | undefined,
      })),
      team2: team2.map((p) => ({
        id: p.id,
        sport_details: p.sport_details as Record<string, unknown> | undefined,
      })),
      matches,
      config,
    })

  return { preview }
}