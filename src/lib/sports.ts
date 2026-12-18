import { addDoc, collection, getDocs } from 'firebase/firestore'
import { db } from './firebase'
import { sportKey, type EloType, type ScoreType, type Sport } from './types'

/** Elenco sport, ordinato per nome. */
export async function fetchSports(): Promise<Sport[]> {
  const snap = await getDocs(collection(db, 'sports'))
  return snap.docs
    .map((d) => ({ ...(d.data() as Record<string, unknown>), id: d.id }) as Sport)
    .sort((a, b) => a.name.localeCompare(b.name, 'it'))
}

/**
 * Crea uno sport (`sports/{autoId}`).
 * Il nome viene normalizzato in minuscolo per la referenza nei match,
 * ma il documento mantiene il nome così com'è (come la vecchia app).
 * `creator` è obbligatorio per le regole Firestore di sicurezza.
 */
export async function createSport(input: {
  name: string
  eloType: EloType
  scoreType: ScoreType
  creatorUid: string
}): Promise<string> {
  const name = input.name.trim()
  if (!name) throw new Error('Il nome dello sport è obbligatorio')
  const ref = await addDoc(collection(db, 'sports'), {
    name,
    iconName: 'sports_soccer',
    eloType: input.eloType,
    scoreType: input.scoreType,
    creator: input.creatorUid,
    eloConfig: {
      kFactor: 32,
      normalDiff: 400,
      normalWinMargin: 1,
      overwhelmingWinMargin: 3,
      impressiveVictoryMultiplier: 2,
    },
    id: '',
  })
  return ref.id
}

/** Mappa chiave-sport → nome leggibile (per la UI). */
export function sportNameBy(sports: Sport[]): Record<string, string> {
  return Object.fromEntries(sports.map((s) => [sportKey(s.name), s.name]))
}
