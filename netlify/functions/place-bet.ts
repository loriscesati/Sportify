/**
 * Netlify Function `place-bet` (POST /api/place-bet via redirect, oppure
 * /.netlify/functions/place-bet): unica via per scommettere — le regole
 * Firestore bloccano ogni scrittura client su `bets` e su `players.lire`.
 *
 * 1. valida l'input (ogni squadra è un SINGOLO giocatore — decisione D1:
 *    le scommesse sono solo 1 contro 1, le bet legacy multi-uid restano
 *    liquidabili ma non più creabili; importo intero; sport 1v1 esistente —
 *    gli sport free-for-all non sono scommettibili perché le loro partite
 *    non hanno `winnerId` 'Team1'/'Team2' liquidabili)
 * 2. ricalcola le quote SERVER-SIDE con lo stesso modulo puro del client
 *    (`src/lib/odds.ts`) — il client non può influenziarle
 * 3. in transazione: rilegge il saldo, addebita le lire e crea la scommessa
 */
import { computeOdds, normalizeOddsConfig } from '../../src/lib/odds.js'
import { db } from './lib/admin.js'
import { badRequest, fail, ok, parseJsonBody, requireUid, failedPrecondition, type FnEvent, type FnResponse } from './lib/http.js'

const MAX_BET = 1_000_000

interface PlaceBetRequest {
  sport?: unknown
  team1?: unknown
  team2?: unknown
  predictedWinner?: unknown
  betAmount?: unknown
}

interface PlaceBetResponse {
  betId: string
  odds: { team1: number; team2: number }
  potentialWin: number
  lireBalance: number
}

/**
 * Squadra valida: array con UN SOLO uid (decisione D1 — le nuove scommesse
 * sono esclusivamente 1 contro 1; lo schema resta `string[]` per coerenza
 * con i doc bet esistenti e con la liquidazione).
 */
function parseTeam(value: unknown, label: string): string[] {
  if (!Array.isArray(value) || value.length !== 1) {
    throw badRequest(`Squadra ${label}: ammesso un solo giocatore (scommesse 1 contro 1)`)
  }
  const uid = value[0]
  if (typeof uid !== 'string' || uid.length === 0) throw badRequest(`Squadra ${label}: uid non valido`)
  return value as string[]
}

export default async function handler(event: FnEvent): Promise<FnResponse> {
  try {
    const uid = await requireUid(event)
    const data = parseJsonBody<PlaceBetRequest>(event)

    // ---- validazione input -------------------------------------------------
    if (typeof data.sport !== 'string' || data.sport.trim().length === 0) {
      throw badRequest('Sport mancante')
    }
    const sport = data.sport.trim().toLowerCase()
    const team1 = parseTeam(data.team1, '1')
    const team2 = parseTeam(data.team2, '2')
    const overlap = team1.filter((x) => team2.includes(x))
    if (overlap.length > 0) throw badRequest('Gli stessi giocatori non possono stare in entrambe le squadre')
    if (data.predictedWinner !== 'Team1' && data.predictedWinner !== 'Team2') {
      throw badRequest('Seleziona il vincitore previsto (Team1 o Team2)')
    }
    if (
      typeof data.betAmount !== 'number' ||
      !Number.isInteger(data.betAmount) ||
      data.betAmount < 1 ||
      data.betAmount > MAX_BET
    ) {
      throw badRequest(`L'importo deve essere un intero tra 1 e ${MAX_BET} lire`)
    }
    const betAmount = data.betAmount

    // ---- guard sport: deve esistere ed essere 1 contro 1 ---------------------
    // Le scommesse si liquidano solo su partite 1v1 (winnerId 'Team1'/'Team2'):
    // gli sport free-for-all non hanno partite liquidabili, quindi qui la
    // scommessa va rifiutata (il client filtra, ma il guard server è l'unica
    // via affidabile). La ricerca è case-insensitive perché `sport` è la chiave
    // minuscola mentre `sports.name` mantiene la capitalizzazione originale.
    const sportsSnap = await db.collection('sports').get()
    const sportDoc = sportsSnap.docs.find(
      (d) => String((d.data() as Record<string, unknown>).name ?? '').trim().toLowerCase() === sport,
    )
    if (!sportDoc) throw badRequest(`Sport non trovato: ${sport}`)
    if ((sportDoc.data() as Record<string, unknown>).eloType !== 'oneVsOne') {
      throw badRequest('Le scommesse sono disponibili solo per gli sport 1 contro 1')
    }

    // ---- dati necessari alle quote ------------------------------------------
    const allUids = [...team1, ...team2]
    const playerDocs = await db.getAll(...allUids.map((u) => db.doc(`players/${u}`)))
    const players = new Map<string, { elo: unknown; nome?: string; cognome?: string; lire?: number }>()
    for (const d of playerDocs) {
      if (!d.exists) throw badRequest(`Giocatore non trovato: ${d.id}`)
      const p = d.data() as Record<string, unknown>
      players.set(d.id, {
        elo: p.sport_details,
        nome: p.nome as string,
        cognome: p.cognome as string,
        lire: p.lire as number,
      })
    }

    const configSnap = await db.doc('banco/stats').get()
    const config = normalizeOddsConfig(configSnap.exists ? configSnap.data() : null)

    const matchesSnap = await db.collection('matches').where('sport', '==', sport).get()
    const matches = matchesSnap.docs.map((d) => {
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

    const asOddsPlayers = (team: string[]) =>
      team.map((u) => ({ id: u, sport_details: players.get(u)?.elo as Record<string, unknown> | undefined }))

    const odds = computeOdds({ sport, team1: asOddsPlayers(team1), team2: asOddsPlayers(team2), matches, config })
    if (!odds.available) throw badRequest(odds.reason ?? 'Quote non disponibili per questa scommessa')

    const chosen = data.predictedWinner === 'Team1' ? odds.team1 : odds.team2
    if (!(chosen > 0)) throw badRequest('Quota non valida')
    const potentialWin = Math.floor(betAmount * chosen)

    // ---- transazione: addebito atomico + creazione scommessa -----------------
    const playerRef = db.doc(`players/${uid}`)
    const result = await db.runTransaction(async (tx) => {
      const snap = await tx.get(playerRef)
      if (!snap.exists) throw badRequest('Profilo giocatore non trovato')
      const snapData = snap.data() as { lire?: number } | undefined
      const lire = snapData?.lire ?? 0
      if (lire < betAmount) {
        throw failedPrecondition(`Saldo insufficiente: hai ${lire} lire`)
      }
      const name = (u: string) => {
        const p = players.get(u)
        return `${p?.nome ?? '?'} ${p?.cognome ?? ''}`.trim()
      }
      const betRef = db.collection('bets').doc()
      tx.update(playerRef, { lire: lire - betAmount })
      tx.set(betRef, {
        playerId: uid,
        creator: uid,
        sport,
        sportTitle: sport.toUpperCase(),
        team1,
        team2,
        team1DisplayName: team1.map(name).join(' '),
        team2DisplayName: team2.map(name).join(' '),
        predictedWinner: data.predictedWinner,
        betAmount,
        odds: chosen,
        betType: 'winner',
        potentialWin,
        status: 'pending',
        date: new Date().toISOString(),
      })
      return { betId: betRef.id, lireBalance: lire - betAmount }
    })

    console.info('placeBet', { uid, sport, betAmount, odds: chosen, betId: result.betId })
    const payload: PlaceBetResponse = {
      betId: result.betId,
      odds: { team1: odds.team1, team2: odds.team2 },
      potentialWin,
      lireBalance: result.lireBalance,
    }
    return ok(payload)
  } catch (err) {
    return fail(err)
  }
}
