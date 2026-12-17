# Sportify

PWA (React + TypeScript + Vite) per registrare partite, classifiche ELO e scommesse virtuali in **lire italiane**. Sostituisce la vecchia app Flutter (cartella `VecchiaApp`, tenuta come riferimento).

## Dati

Backend: Firebase progetto **`incredibapp`** (Auth email/password + Firestore), condiviso con la vecchia app.

- `players/{uid}` — profilo giocatore: `lire` (int, party 1.936 = 1 €), `general_elo` (default 500), `sport_details.{sport}.punteggio` (ELO per sport), `total_games_played`, `nome`, `cognome`, `mail`
- `sports/{id}` — sport creati dinamicamente con `eloType` (`oneVsOne`/`freeForAll`), `scoreType` (`simple`/`sets`/`winnerTakesAll`/`countdown`), `eloConfig`
- `matches/{id}` — partite con `scores`, `winnerIds`, `losers`, `eloChanges`, `createdBy`, `date`
- `bets/{id}` — scommesse virtuali con `betAmount`, `odds`, `potentialWin`, `status`
- `banco/stats` — configurazione casa da gioco (percentuali, statistiche)

## Roadmap

- [x] **Fase 0** — Scaffold, Firebase, Auth (registro/login), documento giocatore con 1.936 L., PWA base
- [ ] **Fase 1** — Gestione sport e giocatori (UI)
- [ ] **Fase 2** — Partite + ELO (pairwise per il free-for-all) + classifiche
- [ ] **Fase 3** — Scommesse virtuali in lire
- [ ] **Fase 4** — Rifinitura PWA (icone, offline) + deploy Netlify

## Sviluppo

```bash
npm install
npm run dev      # http://localhost:5173
npm run build    # build di produzione (dist/)
```

> ⚠️ La vecchia app salvava le password in chiaro nei documenti `players`: **non farlo mai** in questa app e rimovere quei campi quando possibile.
