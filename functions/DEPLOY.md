# Deploy Cloud Functions (Sportify)

Le scommesse funzionano solo dopo il deploy di queste due cose:

1. **Regole Firestore aggiornate** (`bets` diventa server-only)
2. **Cloud Functions** (`placeBet` + liquidazione automatica)

Richiedono il **piano Blaze** (pay-as-you-go; l'uso di Sportify sta
sotto la fascia gratuita di Blaze, quindi costo atteso ~0 €).

## Una tantum

```bash
# 1. Attiva il piano Blaze (solo la prima volta)
#    Console → Firebase → incredibapp → Piano → Passa a Blaze

# 2. Login e progetto
firebase login
firebase use incredibapp
```

## A ogni deploy

```bash
# Regole + functions together
firebase deploy --only firestore:rules,functions
```

Oppure separatamente:

```bash
firebase deploy --only firestore:rules
cd functions && npm install && npm run build && cd ..
firebase deploy --only functions
```

> Nota: il build delle functions usa `functions/tsconfig.json` con
> `rootDir: ".."` per condividere `src/lib/odds.ts` ed `src/lib/elo.ts`
> con il client. L'output va in `functions/dist/` e il pacchetto
> dichiara `"main": "dist/functions/src/index.js"` (già configurato).

## Cosa fa cosa

| Funzione | Tipo | Ruolo |
|---|---|---|
| `placeBet` | callable | Unica via per scommettere: ricalcola le quote server-side, addebita le lire e crea il bet in una transazione. |
| `onMatchCreated` | trigger Firestore (`matches/{id}`) | Appena nasce una partita liquidà le scommesse pendenti con le stesse squadre (anche invertite). I pareggi (`winnerId: ''`) non liquidano. |
| `settleBets` | callable | Backfill idempotente: cerca per ogni bet `pending` la partita già decisa corrispondente e la liquidà (recupera anche i bet ereditati dalla vecchia app, mai liquidati per via del bug sul campo `winner`). |

## Verifica dopo il deploy

```bash
firebase functions:list
```

Poi dall'app: piazza una scommessa di prova (deve scala il saldo) e
registra la partita corrispondente → il bet passa a `won`/`lost` e le
statistiche in `banco/stats` si aggiornano.

## Rollback

- Le regole vecchie permettono ancora la creazione client di bet: se
  serve tornare indietro, riesegui le regole precedenti dalla Console.
- Le functions si possono togliere con
  `firebase functions:delete placeBet --force` ecc. (non serve per
  disabilitarle: basta non chiamarle; il trigger inattivo non costa).