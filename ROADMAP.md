# Roadmap Sportify — costruzione solida, per fasi

> Principio guida: **una fase alla volta**. Ogni fase si chiude solo quando i
> suoi "criteri di fatto" sono verificati. Niente refactor grandi a metà
> fase, niente funzionalità nuove prima della fase corrente.

## Stato attuale

| Fase | Stato |
|---|---|
| 0 — Scaffold, auth, regole base | ✅ `34dd0c1`, `a2efaf7` |
| 1 — Sport, partite, ELO, classifiche | ✅ `fa155df` |
| 2 — Scommesse (quote server-side, functions) | ✅ codice `197eea0` — **deploy pendente** |
| A — Deploy live + verifica end-to-end scommesse | ⏳ bloccata (serve Blaze + login, solo tu) |
| B — Test automatici su emulator | ✅ `50b311a` `d1ca12d` `b4ad92d` |
| C — Indurimento e sicurezza residua | ✅ codice + test (48 unit, 37/37 emulator); deploy insieme ad A |
| D — PWA: icone, offline, collaudo iPhone | ⏳ non iniziata |
| E — GitHub + CI + Netlify | ⏳ non iniziata |

---

## Piano di esecuzione — regole di lavoro (gate espliciti)

Principi non negoziabili, per costruire senza fretta:

1. **Una fase alla volta.** Si passa alla fase successiva solo quando i
   criteri di fatto della precedente sono verificati e committati.
2. **Verde prima di ogni commit.** `npm test` (48 unit) sempre;
   `npm run test:emulator` (37 integration) quando si tocca functions,
   scommesse o liquidazione.
3. **Niente fitur nel piatto della fase corrente.** Le idee nuove nascono
   in Fase F (backlog), non a metà fase.
4. **Decisione esplicita, mai assunzione.** Ogni bivio va posto con opzioni
   e raccomandazione (sezione "Decisioni da prendere insieme").
5. **Live una volta sola, e verificata.** Ogni cambiamento live (deploy,
   rules, backfill) ha la sua checklist manuale e si esegue solo quando
   tutto il resto è verde.
6. **Tabella stato onesta.** Si aggiorna a ogni fase chiusa, con i commit
   di riferimento.

### Sequenza e responsabili

| Passo | Cosa | Chi | Bloccato da |
|---|---|---|---|
| 1 | Decisione **D1**: partite N-vs-M (vedi in fondo) | ✅ risolta: opzione (a) 1-vs-1 | — |
| 2 | **Fase C** — indurimento: rules strette (repo), audit read-only, errori client | ✅ codice+test; audit live eseguito | — |
| 3 | **Fase A** — deploy unico (functions + rules), smoke live, backfill legacy | tu, con i miei comandi | Blaze + login; C consigliata prima |
| 4 | **Fase D** — PWA: icone, offline, collaudo iPhone | io | nessuna (parzialmente in parallelo ad A) |
| 5 | **Fase E** — GitHub, CI, Netlify, tag `v1.0.0` | insieme | A e D chiuse |
| 6 | **Fase F** — backlog post-lancio, a priorità | insieme | lancio |

Perché C prima di A: **un solo evento di deploy** con rules indurite e
functions testate, e l'audit verifica l'integrità dei dati *prima* che
qualcosa cambi sul live. A resta comunque slegata dal resto: se vuoi
deployare subito si può — costo: un secondo deploy delle rules dopo C.

---

## Fase A — Deploy live e verifica end-to-end *(spettatore: tu)*

Obbligatorio prima di toccare qualsiasi cosa che tocca le scommesse live.

1. Piano Blaze + `firebase login` + `firebase use incredibapp`.
2. `firebase deploy --only firestore:rules,functions` (vedi `functions/DEPLOY.md`).
3. Smoke test live con account di prova:
   - scommessa di prova → saldo scalato, bet doc con schema corretto;
   - registrazione partita corrispondente → bet liquidato (vinto/perso);
   - `banco/stats` aggiornato coerentemente;
   - seconda scommessa identica sulla stessa partita → **nessun doppio
     pagamento** (idempotenza del trigger).
4. Backfill: invocare il callable `settleBets` per il bet legacy
   `b3gLmXZHHHHUc8hG4ORS` mai liquidato dalla vecchia app.

**Criteri di fatto**: i 4 punti sopra verificati a mano sul live.

## Fase B — Test automatici su emulator ✅ *(completata — nota in fondo alla sezione)*

Le functions oggi sono testate solo a livello di modulo puro (quote, ELO).
Manca la prova del comportamento atomico/transazionale.

> **Fix di consistenza fatti prima dei test** (chiuso il buco FFA):
> le scommesse sono ora consentite **solo agli sport `oneVsOne`** — filtro
> client in `BettingPage` + guard server in `placeBet` (lo sport deve
> esistere in `sports/` ed essere 1v1; senza guard le scommesse sugli sport
> free-for-all sarebbero state permanenti non-liquidabili). Resta aperta la
> decisione sulle partite a squadre N-vs-M (vedi "Decisioni da prendere
> insieme").

1. Setup `firebase emulators:*` nello script di test (`firebase-tools` come
   devDependency; gli emulator girano in locale, senza Blaze).
2. Test integration `placeBet`:
   - validazioni (team vuoti, sovrapposti, >5, importo non intero/fuori range,
     saldo insufficiente);
   - ricalcolo quote server-side (il client non può iniettare quote false);
   - addebito atomico: due scommesse concorrenti non possono spendere più
     del saldo.
3. Test integration liquidazione:
   - 1v1, FFA, orientamento invertito delle squadre;
   - pareggio → bet resta `pending`;
   - doppia esecuzione → idempotente;
   - `banco/stats` sommabile correttamente (4+1 scommesse → media esatta).
4. Property test ELO: per ogni partita, somma delle variazioni = 0 per ogni
   coppia (zero-sum pairwise), `general_elo` = media degli sport.
5. GitHub Actions (la creeremo in Fase E, ma gli script di test già da ora):
   `tsc -b` + `vitest run` + test emulator in CI.

**Criteri di fatto**: suite verde in locale e ripetibile con un comando
(`npm test` include gli integration test).

> **✅ FASE B COMPLETATA (dic 2026)** — harness emulator funzionante:
> `npm run test:emulator` → **21/21 integration test verdi** (12 `placeBet` +
> 9 liquidazione) più le 44 unit test (`npm test`).
>
> Note implementative emerse:
> - Trigger `onMatchCreated` asincrono: i test che seminano partite con
>   vincitore e POI scommesse pendenti coincidenti usano `awaitFlush()`
>   (helpers) per evitare race non deterministiche.
> - Bug trovato e fixato: `settleAllPendingBets` contava come `settled` anche
>   le transazioni no-op (scommessa già liquidata da un trigger concorrente).
> - Il winner delle partite 1v1 si legge da `winnerId` ('Team1'/'Team2');
>   nelle FFA `winnerId` contiene l'uid del primo vincitore (collisione
>   semantica documentata).
> - Item 4 (property test ELO zero-sum): coperto dalle unit test pure su
>   `src/lib/elo.ts` (pairwise tutti-vs-tutti, somma variazioni = 0).

## Fase C — Indurimento e sicurezza residua ✅ *(codice+test completati; deploy con Fase A)*

Rischi noti e documentati in `firestore.rules`: un client autenticato
malevolo può alterare ELO/statistiche altrui e creare partite/sport a proprio
nome. Le `lire` sono al riparo (congelate + liquidazione server-side).

1. **Decisione** (con te): quanto chiudere il Risiko ELO?
   - opzione leggera: regole più strette (es. update ELO solo se chi aggiorna
     è tra i partecipanti della partita — verificabile via get);
   - opzione forte: registrazione partite via callable (come le scommesse);
     costo: più lavoro e una migration del flusso attuale.
2. Script di audit read-only (`audit.mts`): somma `banco/stats` vs bet reali,
   ELO dei giocatori vs ricalcolo dalle partite, bet orfani, sport senza
   partite. Da eseguire dopo ogni deploy delle functions.
3. Gestione errori client per le chiamate functions (non deployata, offline,
   timeout) con messaggi chiari in italiano.

**Criteri di fatto**: audit senza incongruze sul live; la decisione ELO è
documentata qui sotto.

> **✅ FASE C COMPLETATA (dic 2026)** —Decisioni e implementazione:
>
> - **ELO → opzione leggera** con puntatore obbligatorio: ogni update sui
>   campi ELO/statistiche di `players/{uid}` deve includere `last_match_id`
>   (nuovo tra le chiavi modificate → la stessa partita non è riapplicabile),
>   la partita deve esistere, il `creator` della partita deve essere chi
>   aggiorna e il giocatore deve essere in `players[]` della partita
>   (`isMatchResultUpdate` in `firestore.rules`). Vale anche per il proprio
>   documento: chi registra aggiorna l'ELO di tutti i partecipanti.
> - **`lire` congelate**: nessun branch client le tocca; bets e banco sono
>   scrittura solo server (Admin SDK). `settleBets` callable con guard
>   `request.auth` (API firebase-functions v6: `request.auth`, niente
>   `context`).
> - **D1 applicata**: scommesse solo 1-vs-1 (team di un singolo uid),
>   applicata client (`BettingPage`) e server (`place-bet.ts` `parseTeam`).
> - **Scoperta importante (prova alla mano)**: le regole Firestore valutano
>   `get()`/`exists()` sullo **stato committato**: un documento scritto con
>   `tx.set` nella stessa transazione NON è visibile alle regole. Quindi
>   `recordMatch` (`src/lib/matches.ts`) ora è in **due step**: (1) transazione
>   che legge i giocatori, calcola gli ELO e committa il match; (2) transazione
>   che ri-legge i giocatori e aggiorna ELO/statistiche col puntatore
>   `last_match_id` (i retry sono sicuri: il puntatore è monouso).
> - Errori client: `src/lib/errors.ts` (`callableErrorMessage`) + messaggi
>   italiani nei test emulator.
> - Test: **48/48 unit**, **37/37 emulator** (13 settlement + 10 place-bet +
>   14 rules con client SDK reale), build di produzione verde.
>
> **Audit live (`node scripts/audit.mts`, dic 2026)** — 9 players, 93
> matches, 1 bet, 15 sports:
> - ❌ 1 incongruenza legacy: `matches/kBnkTeFhqVovY0REtPbH` (calcio, FFA
>   3 giocatori) ha `eloChanges` non zero-sum (24+24−24=+24): la vecchia app
>   non usava il pairwise. **Accettata** come dato legacy (non blocca il
>   deploy: il nuovo codice è zero-sum; un eventuale ricalcolo one-off è
>   backlog Fase F).
> - ⚠ `banco/stats` (1 scommessa risolta, 1000 L incassati) non ha bet
>   corrispondente: la vecchia app ha liquidato una scommessa poi rimossa.
>   Accettato come quirk legacy.
> - ⚠ `general_elo` di 8 giocatori discosta dalla media dei loro sport (la
>   vecchia app lo calcolava diversamente): si riallinea da sole dopo le
>   prime partite della nuova app (media degli sport, come da schema).
> - ⚠ sport "Casuale" (vecchio seed) senza partite; 1 partita con sport key
>   "freccette" non registrata tra gli sport: inerti, nessun effetto.
> - ℹ il bet legacy `b3gLmXZHHHHUc8hG4ORS` (briscola 2v2) resta `pending`
>   senza partita corrispondente: da liquidare a mano dopo il deploy
>   (registrando la partita), come da piano Fase A.

## Fase D — PWA solida su iPhone

1. Icone reali (placeholder ora), splash icon, `apple-touch-icon`.
2. Offline: strategica SW — le letture (classifiche, storico) degradano a
   cache; le scritture mostrano errore chiaro se offline.
3. Prompt "installa" e verifica reale: Safari iPhone → share → Add to Home
   Screen, standalone, safe-area, keyboard che non copre i form.
4. Passata UX: stati vuoti, loading, errori tradotti, conferme prima delle
   azioni irreversibili.

**Criteri di fatto**: installata su iPhone reale, funziona in standalone,
nessun layout rotto a 375px.

## Fase E — Consegna: GitHub + CI + Netlify

1. Repo GitHub (tu lo crei; prima del primo push spostare
   `inspect-live.mts` in `scripts/` o in `.gitignore` — è tool di
   ispezione locale, non codice dell'app).
2. GitHub Actions: lint/type/test/build a ogni push; deploy functions solo
   se verdi.
3. Netlify: build da repo, redirect SPA, dominio aggiunto agli **authorized
   domains** di Firebase Auth (senza questo il login muore).
4. Tag `v1.0.0` solo dopo Fase D collaudata.

**Criteri di fatto**: push su GitHub → build verde → sito live → login e
scommesse funzionanti dal dominio Netlify su iPhone.

## Fase F — Dopo il lancio (backlog, non promesso)

- App Check (mitiga abuse da client non autentici);
- export giornaliero Firestore (backup);
- statistiche banco più ricche (grafici, storico scommesse);
- notifiche "la tua scommessa è stata liquidata".

---

## Ordine consigliato

```
D1 ✅ ──> C ✅ ──> A (tu) ──> D ──> E ──> v1.0.0 ──> F (backlog)
                            (D in parallelo ad A se vuoi accelerare)
```

- B è chiusa e non blocca nulla: gli emulator non richiedono Blaze e i
  test rendono C e D sicuri da cambiare.
- C prima di A = un solo evento di deploy e audit dei dati prima che il
  live cambi. A resta slegata: se preferisci deployare subito, si può —
  costo: un secondo deploy delle rules dopo C.

## Decisioni da prendere insieme

- [x] Fase C: rischio ELO — **risolto: opzione leggera** con puntatore
      obbligatorio `last_match_id` validato dalle regole (vedi Fase C).
- [ ] Fase E: nome repo GitHub e organizzazione Netlify.
- [x] **Partite a squadre (N-vs-M) nelle scommesse** — **risolto: opzione
      (a)**, scommesse solo 1-vs-1 (client + server). Le bet multi-uid legacy
      restano liquidabili solo registrando a mano la partita corrispondente
      (caso noto: `b3gLmXZHHHHUc8hG4ORS`, briscola 2v2 → Fase A).