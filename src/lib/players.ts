import { collection, doc, getDoc, getDocs } from 'firebase/firestore'
import { db } from './firebase'
import type { Player } from './types'

/**
 * Carica il documento giocatore `players/{uid}`.
 *
 * Non crea automaticamente il profilo se manca: la creazione è
 * responsabilità della registrazione (`registerPlayer`), che imposta i
 * valori iniziali richiesti dalle regole Firestore. Un profilo
 * assente qui indica un account in stato inconsistente e va segnalato.
 */
export async function fetchPlayer(uid: string): Promise<Player> {
  const snap = await getDoc(doc(db, 'players', uid))
  if (!snap.exists()) {
    throw new Error(
      'Profilo giocatore non trovato. Contatta un amministratore.',
    )
  }
  // Un solo cast al confine dello schema: i documenti legacy hanno
  // campi extra coperti dalla firma di indice di `Player`.
  return { ...(snap.data() ?? {}), id: snap.id } as Player
}

/** Nome visualizzato compatto: "Mario R.". */
export function shortName(p: Player): string {
  const c = p.cognome?.trim()
  return c ? `${p.nome} ${c.charAt(0).toUpperCase()}.` : p.nome
}

/**
 * Tutti i giocatori, ordinati per cognome.
 * Usato dalle classifiche e dal selettore partecipanti.
 */
export async function fetchAllPlayers(): Promise<Player[]> {
  const snap = await getDocs(collection(db, 'players'))
  return snap.docs
    .map((d) => ({ ...(d.data() as Omit<Player, 'id'>), id: d.id }) as Player)
    .sort((a, b) =>
      `${a.cognome} ${a.nome}`.localeCompare(`${b.cognome} ${b.nome}`, 'it'),
    )
}
