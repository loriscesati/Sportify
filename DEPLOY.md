# Guida al deploy — E-ante → C-deploy → v1.0.0

Progetto Firebase: `incredibapp` (piano Spark). Funzioni: Netlify Functions
(`netlify/functions/`), non Cloud Functions. Il repo è già verde in locale:
50 unit test, build ok, lint senza warning nuovi.

> **Audit pre-push (fatto)**: nessun secret nel repo — la `apiKey` web è
> pubblica per design, `FIREBASE_SERVICE_ACCOUNT` è letta solo dalla function
> via env. Ignorati già: `dist/`, `*.log`, `graphify-out/`, `node_modules/`.

---

## 1. Repo GitHub

Decisioni da prendere: **nome** e **visibilità** (consigliata: privata —
è un'app personale; `VecchiaApp/` è riferimento interno, non contiene
materiali secretati: le `apiKey` Flutter sono pubblica per design).

```bash
git remote add origin git@github.com:<UTENTE>/<REPO>.git
git push -u origin main
```

Al primo push su `main` parte la CI (`.github/workflows/ci.yml`:
lint + test + build). Verde su GitHub = pronto per Netlify.

## 2. Sito Netlify

1. Netlify → **Add new site** → **Import an existing project** → GitHub →
   seleziona il repo.
2. Build: nessun campo da compilare — legge `netlify.toml`
   (`npm run build`, publish `dist`, functions `netlify/functions`,
   redirect SPA già configurato).
3. **Secret** (Site configuration → Environment variables → Add a variable):
   - `FIREBASE_SERVICE_ACCOUNT` = **contenuto intero** del file JSON della
     service account: Firebase console → ⚙️ Impostazioni progetto →
     **Account di servizio** → **Genera nuova chiave privata** → incolla
     tutto il JSON come valore.
   - Il file JSON **non va mai nel repo** né in chat: solo nel pannello
     Netlify (e va cancellato dal disco subito dopo).
4. **Deploy site**. Annota il dominio assegnato, es.
   `https/<nome>.netlify.app` (rinominabile in Site settings → Domain).

## 3. Dominio Auth su Firebase (senza questo il login muore)

Firebase console → progetto `incredibapp` → **Authentication** → **Settings**
→ **Dominio autorizzati** → **Aggiungi dominio** → `<nome>.netlify.app`
(solo host, senza `https://`). Se in futuro metti un dominio custom, aggiungi
anche quello.

## 4. C-deploy — rules Firestore

```bash
npx firebase login            # interattivo la prima volta (Spark basta per le rules)
npx firebase deploy --only firestore:rules
```

Le functions **non** si deployano con Firebase (vivono su Netlify): ogni
push su `main` redeploya il sito + functions automaticamente.

## 5. Audit post-deploy

```bash
node scripts/audit.mts
```

Atteso: **zero ERROR** (le WARN legacy sono tollerate e documentate in
ROADMAP Fase C).

## 6. Smoke live (a mano)

1. Apri il sito Netlify sull'iPhone → installa la PWA → login.
2. Registra una partita → ELO aggiornati, riepilogo corretto.
3. Piazza una scommessa 1-vs-1 → compare in "Le mie scommesse" (statuto
   *In gioco*), il saldo scende.
4. Registra la partita corrispondente → la scommessa si liquidata
   (statuto *Vinta/Persa*, saldo coerente).
5. Checklist completa PWA/iPhone: fine della sezione **Fase D** in
   `ROADMAP.md`.

## 7. Backfill bet legacy

La bet `b3gLmXZHHHHUc8hG4ORS` (briscola 2v2 della VecchiaApp, mai
liquidata) è liquidabile **solo** registrando a mano la partita
corrispondente — decisione D1 opzione (a): scommesse solo 1-vs-1.

## 8. Tag v1.0.0

Solo dopo i punti 5–6 verdi e il collaudo iPhone:

```bash
git tag v1.0.0
git push origin v1.0.0
```