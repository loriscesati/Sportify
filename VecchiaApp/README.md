            Sportify 🏆
Versione 4.0

Sportify è un'applicazione mobile sviluppata in Flutter per gestire tornei, tracciare partite amichevoli e calcolare il ranking dei giocatori utilizzando il sistema Elo.
L'app supporta una vasta gamma di attività, dagli sport classici ai giochi da tavolo, offrendo statistiche dettagliate e un sistema di scommesse virtuali per rendere la competizione ancora più avvincente.

        ✨ Funzionalità Principali

    🏅 Sistema Multi-Sport Unificato
Un'unica interfaccia intelligente per inserire i risultati di diverse discipline:
Sport Classici: ⚽ Calcio, 🎾 Tennis (gestione Set), 🏓 Ping Pong.
Giochi in Scatola: 🎯 Freccette (modalità Countdown), 🤠 Bang, 🧠 Trivia.
Carte: 🃏 Briscola, Poker, ecc.

    📈 Algoritmo Elo Avanzato
Il cuore dell'app è un calcolatore Elo flessibile che si adatta al tipo di gioco:
1 vs 1 / Team vs Team: Sistema a somma zero (es. Calcio, Tennis). I punti persi da una squadra sono guadagnati dall'altra.
Free-For-All (Tutti contro Uno): Per giochi come Carte o Bang. Il vincitore "ruba" una quota di punti da ogni perdente, mantenendo l'equilibrio matematico del sistema.

    📊 Statistiche & Classifiche 
Leaderboard Globale: Classifica aggiornata in tempo reale.
Storico Partite: Log completo di tutte le sfide giocate.
Profilo Giocatore: Statistiche individuali, win-rate e andamento Elo.

    💰 Scommesse Virtuali
Un modulo dedicato ("Betting") che permette agli utenti di piazzare scommesse virtuali sui risultati delle partite, con gestione delle quote e saldo virtuale.

    🛠 Tech Stack
Framework: Flutter (Dart)
Backend & Database: Firebase
Firestore: Database NoSQL per utenti, match e scommesse.
Authentication: Gestione utenti.
Cloud Messaging: Notifiche push per aggiornamenti match.