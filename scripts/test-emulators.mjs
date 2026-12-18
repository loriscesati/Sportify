#!/usr/bin/env node
/**
 * Test di integrazione Sportify sugli emulator Firebase (Fase B roadmap).
 *
 * 1. compila le Cloud Functions (functions/dist deve essere aggiornato)
 * 2. avvia auth + firestore + functions con `firebase emulators:exec`
 * 3. dentro la suite, vitest lancia i test in src/lib/emulator/
 *    (config vitest.emulator.config.ts, sequenziali)
 *
 * Java: usa il JRE portatile installato in ~/.local/share/sportify-tools
 * (override con SPORTIFY_JAVA_HOME). Le porte sono fissate in firebase.json
 * (auth 9099, firestore 8080, functions 5001) e i test ci si appoggiano.
 */
import { spawn } from 'node:child_process'
import { existsSync } from 'node:fs'
import { homedir } from 'node:os'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..')
const PROJECT = 'demo-sportify'
// firebase-tools ≥16 richiede Java ≥25 (il JRE 21 non basta più).
const JAVA_HOME =
  process.env.SPORTIFY_JAVA_HOME ??
  join(homedir(), '.local', 'share', 'sportify-tools', 'jdk-25.0.5.1+2-jre')

function run(cmd, args, opts = {}) {
  return new Promise((resolve) => {
    const child = spawn(cmd, args, { cwd: ROOT, stdio: 'inherit', ...opts })
    child.on('exit', (code) => resolve(code ?? 1))
    child.on('error', (err) => {
      console.error(`Errore avvio ${cmd}:`, err.message)
      resolve(1)
    })
  })
}

if (!existsSync(join(JAVA_HOME, 'bin', 'java'))) {
  console.error(
    `Java non trovato in ${JAVA_HOME}.\n` +
      'Gli emulator richiedono una JRE (≥25 con firebase-tools 16): installa\n' +
      'Temurin 25 oppure indica la cartella con SPORTIFY_JAVA_HOME=/percorso/jre',
  )
  process.exit(1)
}

const env = {
  ...process.env,
  JAVA_HOME,
  PATH: `${join(JAVA_HOME, 'bin')}${process.env.PATH ? `:${process.env.PATH}` : ''}`,
  // Backup esplicito: le env sono già esportate da `emulators:exec`, ma i
  // test non devono dipenderne (le porte sono fissate in firebase.json).
  FIRESTORE_EMULATOR_HOST: process.env.FIRESTORE_EMULATOR_HOST ?? '127.0.0.1:8080',
  FIREBASE_AUTH_EMULATOR_HOST: process.env.FIREBASE_AUTH_EMULATOR_HOST ?? '127.0.0.1:9099',
  // firebase.ts si collega agli emulator solo con questa flag (mai in build
  // di produzione: la variable non è definita → dead code eliminato).
  VITE_EMULATORS: 'true',
}

console.log('→ Build functions…')
let code = await run('npm', ['run', 'build'], { cwd: join(ROOT, 'functions'), env })
if (code !== 0) {
  console.error('Build functions fallita.')
  process.exit(code)
}

console.log('→ Emulator (auth, firestore, functions) + vitest…')
code = await run(
  'npx',
  [
    'firebase',
    'emulators:exec',
    '--project',
    PROJECT,
    '--only',
    'auth,firestore,functions',
    'vitest run --config vitest.emulator.config.ts',
  ],
  { env },
)
process.exit(code)
