# Roadmap Sportify — costruzione solida, per fasi

> Principio guida: **una fase alla volta**. Ogni fase si chiude solo quando i
> suoi "criteri di fatto" sono verificati. Niente refactor grandi a metà
> fase, niente funzionalità nuove prima della fase corrente.

## Stato attuale

| Fase | Stato |
|---|---|
| 0 — Scaffold, auth, regole base | ✅ `34dd0c1`, `a2efaf7` |
| 1 — Sport, partite, ELO, classifiche | ✅ `fa155df` |
| 2 — Scommesse (quote server-side, functions) | ✅ codice `197eea0` — **sostituite in Fase N** |
| A — Deploy live + verifica end-to-end scommesse | 🔁 sostituita da C-deploy (vedi sotto) |
| B — Test automatici su emulator | ✅ `50b311a` `d1ca12d` `b4ad92d` |
| C — Indurimento e sicurezza residua | ✅ codice `b1c8f6b` (48 unit, 37/37 emulator); deploy rules dopo Fase N |
| **N — Funzioni su Netlify (addio Blaze)** | ✅ `dfc2b30` (48 unit, 37/37 emulator); deploy con E-ante |
| D — PWA: icone, offline, collaudo iPhone | ✅ `b71278e` (50 unit, 37/37 emulator); collaudo iPhone: tua azione |
| G — Motion & polish UI (temi, pill, odometer, confetti) | ✅ `95bfaa3` (50 unit) |
| H — UI desktop (dock nav, layout wide, hover) | ✅ `3d775ee` (50 unit) |
| E-ante — Repo GitHub + sito Netlify + dominio Auth | ⏳ tua azione; procedura in `DEPLOY.md`, CI pronta |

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
| 3 | **Decisione costo**: niente Blaze, niente carta → funzioni su **Netlify** | ✅ risolta (vedi sotto) | — |
| 4 | **Fase N** — porta `placeBet`/`settleBets` su Netlify Functions, test in-process, client fetch, cancella `functions/` | io | — |
| 5 | **E-ante** — repo GitHub + sito Netlify + secret `FIREBASE_SERVICE_ACCOUNT` + dominio Auth | tu (comandi da me) | N verde |
| 6 | **C-deploy** — deploy rules `firebase login --non-interactive` (Spark basta per le rules), smoke live, backfill bet legacy | tu, con i miei comandi | E-ante |
| 7 | **Fase D** — PWA: icone, offline, collaudo iPhone | ✅ codice+test; collaudo iPhone = te (checklist in fondo alla fase) | — |
| 8 | Tag `v1.0.0` + **Fase F** backlog | insieme | C-deploy e D chiuse |

Perché N prima del deploy: senza Blaze i callable Cloud Functions non sono
disponibili; il piano A originale (deploy `functions` su Firebase) è
morto. Netlify free (125k invocations/mese) copre il fabbisogno e la
service account JSON funziona come secret anche sul piano Spark di Firebase
(l'unica cosa che serve `firebase login` è il deploy delle **rules**, che
su Spark è gratuito e basta).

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

## Fase N — Funzioni su Netlify (niente Blaze, 0 €/mese) ✅ *(codice+test completati; deploy in E-ante)*

Decisione: **nessun piano Blaze, nessuna carta di credito**. Le logiche
server-only (scommesse + liquidazione) vivono in **Netlify Functions**
(`netlify/functions/`), gratis sul piano free (125k invocations/mese).

1. **Porting** di `place-bet.ts` e `settle.ts` in handler Netlify
   (`POST /.netlify/functions/place-bet`, `.../settle-bets`), logica
   identica, messaggi italiani identici, errori via HTTP
   (`400` invalid-argument, `401` unauthenticated, `412` failed-precondition
   = saldo insufficiente, `500` interno).
2. **Auth**: ogni handler verifica il token con
   `admin.auth().verifyIdToken(bearer)`; la service account JSON vive solo
   come secret Netlify `FIREBASE_SERVICE_ACCOUNT`.
3. **Logica pura condivisa**: `src/lib/odds.ts` e `src/lib/elo.ts` restano
   la sola fonte delle quote/ELO (import relativi nei bundle Netlify).
4. **Client**: `src/lib/bets.ts` passa da `httpsCallable` a `fetch`
   stesso-origine di (override `VITE_FUNCTIONS_URL` per dev locale);
   `src/lib/errors.ts` rimappa la forma HTTP mantenendo gli stessi
   messaggi italiani; `recordMatch` invoca `settle-bets` dopo FASE 2
   (nessun trigger "match creato" su Netlify → il client chiama;
   `settleAllPendingBets` è idempotente).
5. **Test**: gli handler si invocano **in-process** nei test emulator
   (niente functions emulator); `verifyIdToken` usa l'Auth emulator
   (firebase-admin rileva `FIREBASE_AUTH_EMULATOR_HOST`, token non
   firmato, nessuna rete). Suite invariata: 10 place-bet + 13 settlement
   + 14 rules.
6. **Cleanup**: cancellata `functions/` (recuperabile dalla history git),
   `netlify.toml` (build, publish `dist`, SPA redirect), `firebase-admin`
   da devDependency a dependency, `inspect-live.mts` in `scripts/`.

**Criteri di fatto**: `npm test` verde, `npm run test:emulator` verde
(stessi 37 test), build di produzione ok, un commit su `main`.

**Dopo N (E-ante, tu)**: crea repo GitHub e sito Netlify, imposta il
secret `FIREBASE_SERVICE_ACCOUNT`, pusha, aggiungi il dominio Netlify agli
**authorized domains** di Firebase Auth. Poi **C-deploy**:
`firebase login --non-interactive` → `firebase deploy --only firestore:rules`
(su Spark funziona, gratis) → smoke live + backfill bet legacy
`b3gLmXZHHHHUc8hG4ORS`.

## Fase D — PWA solida su iPhone ✅ *(codice+test completati; collaudo iPhone: tua azione)*

1. Icone reali (placeholder ora), splash icon, `apple-touch-icon`.
2. Offline: strategica SW — le letture (classifiche, storico) degradano a
   cache; le scritture mostrano errore chiaro se offline.
3. Prompt "installa" e verifica reale: Safari iPhone → share → Add to Home
   Screen, standalone, safe-area, keyboard che non copre i form.
4. Passata UX: stati vuoti, loading, errori tradotti, conferme prima delle
   azioni irreversibili.

**Criteri di fatto**: installata su iPhone reale, funziona in standalone,
nessun layout rotto a 375px.

### Cosa è stato fatto (codice)

- **Icone reali** generate da `public/favicon.svg` (rettangolo scuro, anello
  azzurro, "S" oro) con `scripts/generate-icons.mjs` (one-off, deps
  `@resvg/resvg-js` + `dejavu-fonts-ttf` via `npm i --no-save`, non in
  package.json): `pwa-192x192.png`, `pwa-512x512.png`,
  `pwa-maskable-512x512.png` (full-bleed, safe-zone 80% rispettata) e
  `apple-touch-icon.png` 180×180 (full-bleed, iOS la usa come splash).
  Manifest e link `apple-touch-icon` puntano ora alle varianti corrette;
  rimosso `public/icons.svg` (sprite avanzato, non referenziato).
- **Offline letture/scritture**: `firebase.ts` usa `initializeFirestore` +
  `persistentLocalCache()` (IndexedDB, guard su `typeof indexedDB` per i test
  node/emulator); SW con `navigateFallback: /index.html` (deep link offline)
  e denylist `.netlify/`; `OfflineBanner` avvisa quando si perde la rete.
- **Scritture offline**: `errors.ts` riconosce lo stato offline
  (`navigator.onLine`) e dà messaggio dedicato anche per `fetch` rifiutato;
  nuovo `dataErrorMessage()` per gli errori Firestore (permessi/generico),
  applicato a tutte le pagine (niente più `e.message` grezzo in inglese).
- **Install prompt**: `InstallPrompt` intercetta `beforeinstallprompt`
  (Chromium: bottone "Installa"), iOS Safari mostra le istruzioni manuali
  "Condividi → Aggiungi a Home"; dismiss ricordato in localStorage, banner
  assente in standalone.
- **UX pass**: stati vuoti/loading già presenti su tutte le pagine; non
  esistono azioni distruttive in UI (nessuna delete), quindi nessuna conferma
  extra richiesta; la conferma implicita delle scommesse resta il submit
  esplicito con saldo e vincita potenziale mostrati prima.
- **Verifica**: 50/50 unit (+2 offline), 37/37 emulator, lint invariato
  (warning pre-esistenti fuori scope), build ok.

### Collaudo iPhone (tua azione, dopo deploy)

1. Safari → Condividi → **Aggiungi a Home** → l'icona è quella nuova (anello
   azzurro su scuro, senza sfondo bianco).
2. Apri dall'icona: si apre in **standalone** (senza barra Safari), splash
   scura, safe-area rispettata (notifica/Dynamic Island, home indicator).
3. Modalità aereo: la shell si apre, le letture mostrano dati in cache,
   compare il banner "Sei offline", una scommessa dà errore chiaro.
4. A 375px: BottomNav a 6 tab senza tagli, form sfruttabili, la tastiera non
   copre i campi.

## Fase G — Motion & polish UI ✅ *(codice + test completati)*

Migliorie UI approvate una a una, mobile-first (desktop UI più avanti):

1. **Temi chiaro/scuro con wipe radiale**: palette dual (`[data-theme]` su
   `<html>`, variabili semantiche `--bg`/`--surface`/`--text`/…), toggle ☀/🌙
   in alto a destra in HomePage, transizione `clip-path: circle()` dal punto
   del tap via View Transitions (fallback istantaneo dove VT non esiste),
   scelta persistita in localStorage + `prefers-color-scheme`, script
   anti-FOUC in `index.html`. File: `context/themeContext.ts`,
   `context/ThemeContext.tsx`, `components/ThemeToggle.tsx`.
2. **Bottom nav con pill scorrevole**: `--nav-active` (indice da
   `useLocation`) sposta la pill con `translateX` e micro-squash
   `--ease-spring` al cambio tab.
3. **Odometer sui numeri**: `components/AnimatedNumber.tsx` — count-up rAF
   ~600ms ease-out cubic, formattazione `it-IT`, delta ELO con segno
   esplicito (+/−), statico se `prefers-reduced-motion`. Applicato a lire
   (HomePage, BettingPage, MyBetsPage), badge ELO (LeaderboardsPage) e delta
   ELO del riepilogo partita (NewMatchPage).
4. **Confetti DIY**: `components/ConfettiBurst.tsx` — canvas ~90 righe,
   gravità + attrito, palette oro/azzurro/verde/arancio, una tantum nel
   riepilogo quando l'utente loggato ha vinto (delta ELO > 0). Zero
   dipendenze (nessun framer-motion, nessun canvas-confetti).
5. **Bottoni con conferma animata**: `hooks/useConfirmFlash.ts` — dopo un
   submit riuscito il bottone diventa `✓ …` con `confirm-pop` per 1s; su
   NewMatch/Betting si vede il flash prima del cambio alla vista riepilogo.
6. **Fade-in generalizzato**: ogni pagina entra con `fade-in` ease-out
   (rimontaggio a ogni rotta), card e righe di lista con `fade-up`
   squash & stretch e stagger a cascata (40ms/riga).
7. **Token di motion**: `--ease-out`, `--ease-spring`, `--dur-fast/med/slow`
   in `index.css`; `prefers-reduced-motion` rispettato ovunque (blocco
   globale + guardie JS su wipe, odometer e confetti).

**Criteri di fatto**: wipe dal toggle, pill che scorre, odometer e confetti
visibili, nessun layout rotto a 375px, `npm test` verde.

### Verifica

- 50/50 unit, build ok, lint invariato (solo warning pre-esistenti fuori
  scope). `firebase.ts` non toccato → suite emulator non rieseguita.

## Fase H — UI desktop ✅ *(codice + test completati)*

Chiusura dell'item rimandato all'inizio di Fase G ("mobile-first, desktop
UI later"). Solo CSS (`index.css`), zero modifiche TSX, mobile-first
invariato sotto i 900px:

1. **Breakpoint 900px** (tablet landscape e oltre); sotto vale il layout
   mobile attuale, pixel-per-pixel invariato.
2. **Nav → dock flottante**: la bottom nav diventa una pillola centrata in
   basso (max 680px, bordi arrotondati, ombra). Stesso componente e stessa
   pillola scorrevole (larga 1/6 * della dock, l'allineamento resta
   esatto); nessuna collisione con banner offline (in alto) né install
   prompt (che resta sopra la dock).
3. **Layout wide**: `.page` 480 → 680px con più respiro (padding 24px,
   gap 16px), `.card` 380 → 480px, h1 a 1.75rem.
4. **Hover state** (mancavano, ora ci sono) solo dentro
   `@media (hover: hover) and (pointer: fine)` per evitare l'hover
   "appiccicoso" touch: tab non attive → testo pieno, btn → bordo accento
   (primary → accento forte), chip → bordo accento.
5. `prefers-reduced-motion` e wipe del tema invariati (il blocco globale
   resta l'ultimo del file).

**Criteri di fatto**: a ≥900px dock centrata con pillola allineata alle
tab, liste e form leggibili; a <900px identico a prima; `npm test` verde.

### Verifica

- 50/50 unit, build ok, lint invariato (solo warning pre-esistenti fuori
  scope). Solo CSS → suite emulator non rieseguita. Collaudo visivo desktop:
  tua azione (dock, hover, widen).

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
D1 ✅ ──> C ✅ ──> N ✅ ──> E-ante (tu) ──> C-deploy (tu) ──> v1.0.0 ──> F
                             (D ✅ codice; collaudo iPhone dopo deploy)
```

- N è verde in locale (ora 50 unit + 37/37 emulator + build): il deploy live
  arriva con E-ante/C-deploy.
- C-deploy usa `firebase login` solo per le **rules** (Spark, gratis);
  l'audit live (`scripts/audit.mts`) si riesegue dopo, come da Fase C.

## Decisioni da prendere insieme

- [x] Fase C: rischio ELO — **risolto: opzione leggera** con puntatore
      obbligatorio `last_match_id` validato dalle regole (vedi Fase C).
- [ ] Fase E: nome repo GitHub e organizzazione Netlify.
- [x] **Partite a squadre (N-vs-M) nelle scommesse** — **risolto: opzione
      (a)**, scommesse solo 1-vs-1 (client + server). Le bet multi-uid legacy
      restano liquidabili solo registrando a mano la partita corrispondente
      (caso noto: `b3gLmXZHHHHUc8hG4ORS`, briscola 2v2 → Fase A).