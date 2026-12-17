import 'dart:async'; // Per StreamController
import 'dart:convert'; // Per JsonEncoder
import 'dart:math'; // Necessario per la generazione di ID casuali
import 'package:flutter/foundation.dart'; // Per debugPrint e listEquals
import 'package:cloud_firestore/cloud_firestore.dart'; // Importa Firestore

import '../models/player_stats.dart'; // Importa PlayerStats
import '../utils/enum.dart'; // Importa gli enum

class PlayerService {
  // Istanza di Firestore.
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Costruttore privato per il singleton pattern.
  static final PlayerService _instance = PlayerService._internal();

  // Factory constructor per fornire l'unica istanza del servizio.
  factory PlayerService() {
    return _instance;
  }

  // Costruttore interno privato.
  PlayerService._internal();

  // Metodo per generare un ID alfanumerico di 4 caratteri.
  String _generateShortId() {
    const String chars =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
    Random random = Random(); // Importa 'dart:math'
    return String.fromCharCodes(
      Iterable.generate(
        4,
        (_) => chars.codeUnitAt(random.nextInt(chars.length)),
      ),
    );
  }

  // Metodo per verificare se un ID esiste già in una specifica collezione.
  Future<bool> _checkIfIdExists(String collectionName, String id) async {
    try {
      final docSnapshot = await _firestore.collection(collectionName).doc(id).get();
      return docSnapshot.exists;
    } catch (e) {
      debugPrint(
        'Errore durante la verifica dell\'esistenza dell\'ID $id nella collezione $collectionName: $e',
      );
      rethrow; // Rilancia l'errore per la gestione a livello superiore
    }
  }

  // Stream per ottenere la lista di tutti i giocatori in tempo reale da Firestore.
  Stream<List<Map<String, dynamic>>> getAllPlayersStream() {
    return _firestore.collection('players').snapshots().map((snapshot) {
      final players = snapshot.docs.map((doc) {
        return {'id': doc.id, ...doc.data()};
      }).toList();
      debugPrint('PlayerService: Caricati ${players.length} giocatori da Firestore stream.');
      return players;
    });
  }

  // Stream per ottenere i dettagli di un singolo giocatore in tempo reale.
  Stream<Map<String, dynamic>?> getPlayerStream(String playerId) {
    return _firestore.collection('players').doc(playerId).snapshots().map((snapshot) {
      if (snapshot.exists) {
        return {'id': snapshot.id, ...snapshot.data()!};
      }
      return null;
    });
  }

  // Metodo per aggiungere un nuovo giocatore a Firestore.
  Future<void> addPlayer(String uid, Map<String, dynamic> playerJson) async {
    try {
      await _firestore.collection('players').doc(uid).set(playerJson);
      debugPrint('Giocatore aggiunto a Firestore con UID: $uid - Nome: ${playerJson['nome']}');
    } catch (e) {
      debugPrint('Errore durante l\'aggiunta del giocatore a Firestore: $e');
      rethrow;
    }
  }

  // Metodo per aggiornare il punteggio Elo di un giocatore per uno sport specifico
  Future<void> updatePlayerScore(String playerId, String sportKey, int newScore) async {
    try {
      // Aggiorna solo il punteggio Elo
      await _firestore.collection('players').doc(playerId).set({
        'sport_details': {
          sportKey: {
            'punteggio': newScore,
          }
        }
      }, SetOptions(merge: true));

      debugPrint('Punteggio aggiornato per giocatore $playerId in $sportKey a $newScore in Firestore.');

      // Triggera il ricalcolo completo delle statistiche per questo giocatore e sport
      final List<Map<String, dynamic>> allPlayers = await getAllPlayersStream().first;
      final List<Map<String, dynamic>> allMatches = await getAllMatchesStream().first;
      await _calculateAndSavePlayerStats(playerId, sportKey, allPlayers, allMatches);

    } catch (e) {
      debugPrint('Errore durante l\'aggiornamento del punteggio in Firestore per $playerId: $e');
      rethrow;
    }
  }

  // Metodo per aggiornare le lire di un giocatore
  Future<void> updatePlayerLire(String playerId, int newLire) async {
    try {
      final docRef = _firestore.collection('players').doc(playerId);
      await docRef.update({'lire': newLire});
      debugPrint('Lire aggiornate per giocatore $playerId a $newLire in Firestore.');
    } catch (e) {
      debugPrint('Errore durante l\'aggiornamento delle lire in Firestore per $playerId: $e');
      rethrow;
    }
  }

  // Metodo per aggiungere i dati di una partita a Firestore e triggera il ricalcolo delle statistiche
  Future<void> addMatch(Map<String, dynamic> matchData) async {
    try {
      String matchId;
      bool idExists;
      do {
        matchId = _generateShortId();
        idExists = await _checkIfIdExists('matches', matchId);
      } while (idExists);

      await _firestore.collection('matches').doc(matchId).set(matchData);
      debugPrint('Partita aggiunta a Firestore con ID: $matchId.');

      // --- Trigger ricalcolo statistiche per i giocatori coinvolti ---
      final String sportKey = matchData['sport'] as String;
      final List<String> team1PlayerIds = (matchData['team1'] as List).cast<String>();
      final List<String> team2PlayerIds = (matchData['team2'] as List).cast<String>();

      final Set<String> allInvolvedPlayerIds = {...team1PlayerIds, ...team2PlayerIds};

      // Recupera i dati più recenti di tutti i giocatori e tutte le partite
      final List<Map<String, dynamic>> allPlayers = await getAllPlayersStream().first;
      final List<Map<String, dynamic>> allMatches = await getAllMatchesStream().first;

      for (String playerId in allInvolvedPlayerIds) {
        await _calculateAndSavePlayerStats(playerId, sportKey, allPlayers, allMatches);
      }
      debugPrint('Ricalcolo statistiche completato per la partita.');
      // --- Fine ricalcolo statistiche ---

      // --- NUOVA LOGICA DI RISOLUZIONE SCOMMESSE (mantenuta qui) ---
      await _resolvePendingBets(matchData);
      // --- FINE NUOVA LOGICA ---
    } catch (e) {
      debugPrint('Errore durante l\'aggiunta della partita a Firestore: $e');
      rethrow;
    }
  }

  // Metodo per aggiungere i dati di una scommessa a Firestore.
  Future<void> addBet(Map<String, dynamic> betData) async {
    try {
      String betId;
      bool idExists;
      do {
        betId = _generateShortId();
        idExists = await _checkIfIdExists('bets', betId);
      } while (idExists);

      await _firestore.collection('bets').doc(betId).set(betData);
      debugPrint('Scommessa aggiunta a Firestore con ID: $betId.');
    } catch (e) {
      debugPrint('Errore durante l\'aggiunta della scommessa a Firestore: $e');
      rethrow;
    }
  }

  // Stream per ottenere le scommesse di un giocatore con status 'pending'.
  Stream<List<Map<String, dynamic>>> getPlayerBetsStream(String playerId) {
    return _firestore
        .collection('bets')
        .where('playerId', isEqualTo: playerId)
        .snapshots()
        .map((snapshot) {
          final bets = snapshot.docs.map((doc) {
            return {'id': doc.id, ...doc.data()};
          }).toList();
          debugPrint('PlayerService: Caricate ${bets.length} scommesse pending per giocatore $playerId da Firestore stream.');
          return bets;
        });
  }

  // Stream per ottenere lo storico delle partite per uno sport specifico.
  Stream<List<Map<String, dynamic>>> getMatchesBySportStream(String sport) {
    return _firestore
        .collection('matches')
        .where('sport', isEqualTo: sport.toLowerCase())
        .orderBy('date', descending: true)
        .snapshots()
        .map((snapshot) {
          final matches = snapshot.docs.map((doc) {
            return {'id': doc.id, ...doc.data()};
          }).toList();
          debugPrint('PlayerService: Caricate ${matches.length} partite per $sport da Firestore stream.');
          return matches;
        });
  }

  /// Stream per ottenere lo storico di *tutte* le partite presenti nel database.
  Stream<List<Map<String, dynamic>>> getAllMatchesStream() {
    return _firestore.collection('matches').snapshots().map((snapshot) {
      final matches = snapshot.docs.map((doc) {
        return {'id': doc.id, ...doc.data()};
      }).toList();
      debugPrint('PlayerService: Caricate ${matches.length} partite totali da Firestore stream.');
      return matches;
    });
  }

  // Metodo per ottenere i top 3 giocatori per uno sport specifico in tempo reale (Stream).
  Stream<List<List<String>>> getTopThreePlayersStream(String sport) {
    return _firestore
        .collection('players')
        .orderBy('sport_details.${sport.toLowerCase()}.punteggio', descending: true)
        .limit(3)
        .snapshots()
        .map((snapshot) {
          final List<List<String>> topPlayersDetails = [];
          for (var doc in snapshot.docs) {
            final data = doc.data();
            final name = data['nome'] ?? 'Nome';
            final surname = data['cognome'] ?? 'Cognome';
            final score = (data['sport_details']?[sport.toLowerCase()]?['punteggio'] ?? 0).toString();
            topPlayersDetails.add([name, surname, score]);
          }

          while (topPlayersDetails.length < 3) {
            topPlayersDetails.add(['N/A', '', '0']);
          }
          debugPrint('PlayerService: Top 3 giocatori per $sport (da stream): $topPlayersDetails');
          return topPlayersDetails;
        });
  }

  Future<String> readRawPlayersJson() async {
    try {
      final playersQuerySnapshot = await _firestore.collection('players').get();
      final List<Map<String, dynamic>> playersData = [];
      for (var doc in playersQuerySnapshot.docs) {
        playersData.add({'id': doc.id, ...doc.data()});
      }

      final matchesQuerySnapshot = await _firestore.collection('matches').get();
      final List<Map<String, dynamic>> matchesData = [];
      for (var doc in matchesQuerySnapshot.docs) {
        matchesData.add({'id': doc.id, ...doc.data()});
      }

      final betsQuerySnapshot = await _firestore.collection('bets').get();
      final List<Map<String, dynamic>> betsData = [];
      for (var doc in betsQuerySnapshot.docs) {
        betsData.add({'id': doc.id, ...doc.data()});
      }

      final Map<String, dynamic> combinedData = {
        'players': playersData,
        'matches': matchesData,
        'bets': betsData,
      };

      return const JsonEncoder.withIndent(' ').convert(combinedData);
    } catch (e) {
      debugPrint('Errore nella lettura dei dati raw da Firestore: $e');
      return jsonEncode({"error": "Errore nel caricamento dei dati: $e"});
    }
  }

  /// Metodo per risolvere le scommesse in pending.
  /// Viene chiamato automaticamente dopo l'aggiunta di una partita.
  Future<void> _resolvePendingBets(Map<String, dynamic> newMatchData) async {
    try {
      final String matchSport = newMatchData['sport'];
      final List<dynamic> matchTeam1 = newMatchData['team1'];
      final List<dynamic> matchTeam2 = newMatchData['team2'];
      final String matchWinner = newMatchData['winner']; // 'Team1' o 'Team2'

      debugPrint('Risoluzione scommesse per sport: $matchSport, winner: $matchWinner');

      // Convert match teams to Sets for order-independent comparison
      final Set<String> matchTeam1Set = matchTeam1.cast<String>().toSet();
      final Set<String> matchTeam2Set = matchTeam2.cast<String>().toSet();

      final QuerySnapshot betsSnapshot = await _firestore
          .collection('bets')
          .where('status', isEqualTo: 'pending')
          .where('sport', isEqualTo: matchSport)
          .get();

      debugPrint('DEBUG: Found ${betsSnapshot.docs.length} pending bets for sport $matchSport.');

      // Riferimento al documento delle statistiche globali del banco
      final DocumentReference globalStatsRef = _firestore.collection('banco').doc('stats');
      
      // Recupera le statistiche attuali del banco prima di aggiornare
      final DocumentSnapshot globalStatsDoc = await globalStatsRef.get();
      double currentMediaGuadagno = 0.0;
      if (globalStatsDoc.exists) {
        final data = globalStatsDoc.data() as Map<String, dynamic>?;
        currentMediaGuadagno = (data?['MediaGuadagno'] as num?)?.toDouble() ?? 0.0;
      }

      for (var doc in betsSnapshot.docs) {
        final betData = doc.data() as Map<String, dynamic>;
        final String betId = doc.id;

        final List<dynamic> betTeam1 = betData['team1'];
        final List<dynamic> betTeam2 = betData['team2'];
        final String predictedWinnerTeam = betData['predictedWinner']; // 'Team1' or 'Team2' (potentially lowercase)
        final String playerId = betData['playerId'];
        final int betAmount = betData['betAmount'];
        final double odds = betData['odds'];

        // Convert bet teams to Sets for order-independent comparison
        final Set<String> betTeam1Set = betTeam1.cast<String>().toSet();
        final Set<String> betTeam2Set = betTeam2.cast<String>().toSet();

        debugPrint('DEBUG: Bet ID: $betId, Predicted Winner Team: $predictedWinnerTeam');
        debugPrint('DEBUG: Match Winner: $matchWinner');
        debugPrint('DEBUG: Bet Team 1 IDs: $betTeam1');
        debugPrint('DEBUG: Bet Team 2 IDs: $betTeam2');
        debugPrint('DEBUG: Match Team 1 IDs: $matchTeam1');
        debugPrint('DEBUG: Match Team 2 IDs: $matchTeam2');

        bool isSameMatch = false;
        String actualWinningBetTeam = ''; // Will be 'Team1' or 'Team2' from the bet's perspective

        // Check if the bet's teams match the match's teams, regardless of Team1/Team2 assignment
        // Case 1: betTeam1 matches matchTeam1, and betTeam2 matches matchTeam2
        if (betTeam1Set.difference(matchTeam1Set).isEmpty &&
            matchTeam1Set.difference(betTeam1Set).isEmpty &&
            betTeam2Set.difference(matchTeam2Set).isEmpty &&
            matchTeam2Set.difference(betTeam2Set).isEmpty) {
          isSameMatch = true;
          if (matchWinner == 'Team1') {
            actualWinningBetTeam = 'Team1';
          } else {
            actualWinningBetTeam = 'Team2';
          }
          debugPrint('DEBUG: Case 1: Bet teams match match teams directly.');
        }
        // Case 2: betTeam1 matches matchTeam2, and betTeam2 matches matchTeam1 (swapped)
        else if (betTeam1Set.difference(matchTeam2Set).isEmpty &&
            matchTeam2Set.difference(betTeam1Set).isEmpty &&
            betTeam2Set.difference(matchTeam1Set).isEmpty &&
            matchTeam1Set.difference(betTeam2Set).isEmpty) {
          isSameMatch = true;
          if (matchWinner == 'Team1') {
            // If match Team1 won, that corresponds to betTeam2 in the bet
            actualWinningBetTeam = 'Team2';
          } else {
            // If match Team2 won, that corresponds to betTeam1 in the bet
            actualWinningBetTeam = 'Team1';
          }
          debugPrint('DEBUG: Case 2: Bet teams match match teams swapped.');
        }

        if (isSameMatch) {
          debugPrint('Scommessa $betId corrisponde alla partita appena aggiunta.');
          String newStatus;
          double systemGainLoss = 0.0; // Inizializza il guadagno/perdita del sistema per QUESTA scommessa

          // Normalize predictedWinnerTeam to 'Team1' or 'Team2' (capitalized)
          final String normalizedPredictedWinnerTeam =
              predictedWinnerTeam.toLowerCase() == 'team1' ? 'Team1' : 'Team2';

          // The bet wins if the predicted team (from bet's perspective) matches the actual winning team (from bet's perspective).
          if (normalizedPredictedWinnerTeam == actualWinningBetTeam) {
            newStatus = 'won';
            final int potentialWin = (betAmount * odds).floor();
            // Aggiorna le lire del giocatore
            final DocumentSnapshot playerDoc = await _firestore.collection('players').doc(playerId).get();
            if (playerDoc.exists) {
              final int currentLire = (playerDoc.data() as Map<String, dynamic>)['lire'] ?? 0;
              await updatePlayerLire(playerId, currentLire + potentialWin);
              debugPrint('Giocatore $playerId ha vinto $potentialWin Lire.');
            }
            // Calcola il guadagno/perdita per il sistema: vincita dell'utente - spesa dell'utente (sarà negativo)
            systemGainLoss = (betAmount - potentialWin).toDouble(); 
            debugPrint('DEBUG: Predicted winner team ($normalizedPredictedWinnerTeam) matches Actual Winning Bet Team ($actualWinningBetTeam). Bet should be WON. System Gain/Loss: $systemGainLoss');
          } else {
            newStatus = 'lost';
            debugPrint('Giocatore $playerId ha perso la scommessa.');
            // Calcola il guadagno/perdita per il sistema: spesa dell'utente (sarà positivo)
            systemGainLoss = betAmount.toDouble(); 
            debugPrint('DEBUG: Predicted winner team ($normalizedPredictedWinnerTeam) does NOT match Actual Winning Bet Team ($actualWinningBetTeam). Bet should be LOST. System Gain/Loss: $systemGainLoss');
          }
          debugPrint('DEBUG: Final bet status calculated: $newStatus');

          // Aggiorna lo stato della scommessa
          try {
            await _firestore.collection('bets').doc(betId).update({
              'status': newStatus,
            });
            debugPrint('Scommessa $betId aggiornata a: $newStatus');
          } catch (updateError) {
            debugPrint('Errore durante l\'aggiornamento dello stato della scommessa $betId a $newStatus: $updateError');
          }

          // Calcola la nuova media del guadagno
          final double newMediaGuadagno = (currentMediaGuadagno * 3 + systemGainLoss) / 4;
          currentMediaGuadagno = newMediaGuadagno; // Aggiorna per la prossima iterazione se ci sono più scommesse

          // Aggiorna le statistiche globali di guadagno/perdita delle scommesse
          await globalStatsRef.set({
            'Guadagno': FieldValue.increment(systemGainLoss),
            'TotalScommesseRisolte': FieldValue.increment(1), // Incrementa di 1 per ogni scommessa risolta
            'ImportoTotaleScommesso': FieldValue.increment(betAmount), // Aggiunge l'importo scommesso
            'MediaGuadagno': newMediaGuadagno, // Aggiorna la media del guadagno
          }, SetOptions(merge: true));
          debugPrint('Statistiche globali scommesse aggiornate: Guadagno incrementato di $systemGainLoss, Scommesse Risolte incrementate di 1, Importo Totale Scommesso incrementato di $betAmount, Media Guadagno: $newMediaGuadagno.');

        } else {
          debugPrint('DEBUG: Scommessa $betId non corrisponde ai team della partita. Non verrà risolta in questo ciclo.');
        }
      }
    } catch (e) {
      debugPrint('Errore generale durante la risoluzione delle scommesse: $e');
    }
  }

  /// Calcola e salva tutte le statistiche per un giocatore specifico e uno sport.
  /// Questo metodo è il cuore della logica di calcolo lato client.
  Future<void> _calculateAndSavePlayerStats(
    String playerId,
    String sportKey,
    List<Map<String, dynamic>> allPlayersData,
    List<Map<String, dynamic>> allMatchesData,
  ) async {
    // 1. Recupera i dati del giocatore corrente
    final Map<String, dynamic> playerData = allPlayersData.firstWhere(
      (p) => p['id'] == playerId,
      orElse: () => {},
    );

    if (playerData.isEmpty) {
      debugPrint('Giocatore $playerId non trovato per il calcolo delle statistiche.');
      return;
    }

    final String playerName = '${playerData['nome']} ${playerData['cognome']}'.trim();
    final Map<String, dynamic> rawSportDetails = (playerData['sport_details'] as Map<String, dynamic>?) ?? {};
    final int currentElo = (rawSportDetails[sportKey]?['punteggio'] ?? 500) as int;

    // Crea un oggetto PlayerStats vuoto per questo sport
    final PlayerStats stats = PlayerStats(
      playerId: playerId,
      playerName: playerName,
      currentElo: currentElo,
    );

    // 2. Filtra le partite rilevanti per questo giocatore e sport
    List<Map<String, dynamic>> relevantMatches = allMatchesData
        .where((match) =>
            match['sport'] == sportKey &&
            ((match['team1'] as List).contains(playerId) ||
                (match['team2'] as List).contains(playerId)))
        .toList();

    // Ordina le partite per data in ordine crescente per prendere le ultime 30
    relevantMatches.sort((a, b) {
      final dateA = DateTime.tryParse(a['date'] ?? '') ?? DateTime(1900);
      final dateB = DateTime.tryParse(b['date'] ?? '') ?? DateTime(1900);
      return dateA.compareTo(dateB);
    });

    // Prendi solo le ultime 30 partite per il calcolo delle statistiche dinamiche
    final List<Map<String, dynamic>> recentMatches = relevantMatches.length > 30 
        ? relevantMatches.sublist(relevantMatches.length - 30) 
        : relevantMatches;

    // 3. Esegui i calcoli delle statistiche sulle partite recenti
    _performDetailedStatCalculations(stats, recentMatches, sportKey);
    
    // Il rank deve essere calcolato su tutti i giocatori
    stats.rank = _getPlayerRank(playerId, sportKey, allPlayersData);

    // 4. Aggiorna il documento del giocatore in Firestore
    try {
      final Map<String, dynamic> updatedSportData = stats.toFirestore();
      await _firestore.collection('players').doc(playerId).set({
        'sport_details': {
          sportKey: updatedSportData,
        }
      }, SetOptions(merge: true));
      debugPrint('Statistiche aggiornate per giocatore $playerName ($playerId) per sport $sportKey');
    } catch (e) {
      debugPrint('Errore durante il salvataggio delle statistiche calcolate per $playerId: $e');
    }
  }

  /// Esegue i calcoli dettagliati delle statistiche per un PlayerStats.
  /// Questo metodo ora opera solo sulle partite recenti.
  void _performDetailedStatCalculations(PlayerStats stats, List<Map<String, dynamic>> matches, String sportKey) {
    stats.gamesPlayed = 0;
    stats.wins = 0;
    stats.decisiveWins = 0;
    stats.totalPointsScored = 0;
    stats.totalPointsConceded = 0;
    stats.totalWinningScoreDifference = 0;
    stats.totalLosingScoreDifference = 0;

    for (final match in matches) {
      final List<String> team1Ids = (match['team1'] as List).cast<String>();
      final List<String> team2Ids = (match['team2'] as List).cast<String>();
      final String winnerIdentifier = (match['winner'] as String?) ?? ''; 
      final String matchType = match['type']?.toString() ?? '';

      // Questi contatori si riferiscono alle partite *recenti*
      if (team1Ids.contains(stats.playerId) || team2Ids.contains(stats.playerId)) {
        stats.gamesPlayed++;
      }

      bool playerWonMatch = false;
      if (matchType == 'ffa') {
        playerWonMatch = winnerIdentifier == stats.playerId;
      } else { // Team mode
        if (team1Ids.contains(stats.playerId) && winnerIdentifier == 'Team1') {
          playerWonMatch = true;
        } else if (team2Ids.contains(stats.playerId) && winnerIdentifier == 'Team2') {
          playerWonMatch = true;
        }
      }

      if (playerWonMatch) {
        stats.wins++;
      }

      _processMatchScoreAndDifferences(stats, match, sportKey, team1Ids, team2Ids, playerWonMatch);
    }

    // Calcola i tassi e i rating finali dopo aver processato tutte le partite recenti
    stats.winRate = stats.gamesPlayed > 0 ? stats.wins / stats.gamesPlayed : 0.0;
    stats.decisiveWinRate = stats.wins > 0 ? stats.decisiveWins / stats.wins : 0.0;
    stats.attackRating = stats.wins > 0 ? stats.totalWinningScoreDifference / stats.wins : 0.0;
    stats.defenseRating = (stats.gamesPlayed - stats.wins) > 0 ? stats.totalLosingScoreDifference / (stats.gamesPlayed - stats.wins) : 0.0;
  }

  /// Processa il punteggio di una partita per calcolare punti fatti/subiti e scarti.
  void _processMatchScoreAndDifferences(
    PlayerStats stats,
    Map<String, dynamic> match,
    String sportKey,
    List<String> team1Ids,
    List<String> team2Ids,
    bool playerWonMatch,
  ) {
    final String? finalScoreString = match['final_score'] as String?;
    if (finalScoreString == null || finalScoreString.isEmpty) return;

    final String matchType = match['type']?.toString() ?? '';

    int playerMatchScore = 0;
    int opponentMatchScore = 0;
    int setsWon = 0;
    int setsLost = 0;

    // Gestione per Ping-pong, Tennis, Calcetto (formato "score1-score2" o "set1-set2, set3-set4")
    if (sportKey == getSportFirestoreKey(Sport.pingpong) || 
        sportKey == getSportFirestoreKey(Sport.tennis) || 
        sportKey == getSportFirestoreKey(Sport.calcetto)) {
      
      final List<String> scoreEntries = finalScoreString.split(', ').map((s) => s.trim()).toList();
      
      for (var scoreEntry in scoreEntries) {
        if (scoreEntry.contains('-')) {
          final List<String> scores = scoreEntry.split('-');
          if (scores.length == 2) {
            final int? scoreA = int.tryParse(scores[0]);
            final int? scoreB = int.tryParse(scores[1]);

            if (scoreA != null && scoreB != null) {
              int currentPlayerScoreInSet;
              int currentOpponentScoreInSet;

              if (team1Ids.contains(stats.playerId)) {
                currentPlayerScoreInSet = scoreA;
                currentOpponentScoreInSet = scoreB;
              } else {
                currentPlayerScoreInSet = scoreB;
                currentOpponentScoreInSet = scoreA;
              }

              playerMatchScore += currentPlayerScoreInSet;
              opponentMatchScore += currentOpponentScoreInSet;

              if (sportKey == getSportFirestoreKey(Sport.tennis)) {
                if (currentPlayerScoreInSet > currentOpponentScoreInSet) {
                  setsWon++;
                } else if (currentOpponentScoreInSet > currentPlayerScoreInSet) {
                  setsLost++;
                }
              }
            }
          }
        }
      }
    } 
    // Gestione per i giochi di carte (formato "playerID:score, playerID:score" o "Team1:score,Team2:score")
    else if (getCardGameFromFirestoreKey(sportKey) != null) {
      final Map<String, int> parsedScores = _parseCardGameScores(finalScoreString);

      if (matchType == 'ffa') {
        playerMatchScore = parsedScores[stats.playerId] ?? 0;
        final List<String> allOpponentIds = (team1Ids + team2Ids).where((id) => id != stats.playerId).toList();
        for (var oppId in allOpponentIds) {
          opponentMatchScore += parsedScores[oppId] ?? 0;
        }
      } else { // Team mode
        if (team1Ids.contains(stats.playerId)) {
          playerMatchScore = parsedScores['Team1'] ?? 0;
          opponentMatchScore = parsedScores['Team2'] ?? 0;
        } else if (team2Ids.contains(stats.playerId)) {
          playerMatchScore = parsedScores['Team2'] ?? 0;
          opponentMatchScore = parsedScores['Team1'] ?? 0;
        }
      }
    }

    stats.totalPointsScored += playerMatchScore;
    stats.totalPointsConceded += opponentMatchScore;

    // Calcolo scarto per Attacco/Difesa e Decisività
    if (playerWonMatch) {
      final int scoreDifference = (playerMatchScore - opponentMatchScore).abs();
      stats.totalWinningScoreDifference += scoreDifference;

      // Decisività: distacco maggiore a 4 (per ping-pong/calcetto e giochi di carte)
      // o 2 set (per tennis)
      if (sportKey == getSportFirestoreKey(Sport.pingpong) || sportKey == getSportFirestoreKey(Sport.calcetto) || getCardGameFromFirestoreKey(sportKey) != null) {
        if (scoreDifference > 4) {
          stats.decisiveWins++;
        }
      } else if (sportKey == getSportFirestoreKey(Sport.tennis)) {
        if ((setsWon - setsLost).abs() >= 2) {
          stats.decisiveWins++;
        }
      }
    } else { // Player lost
      final int scoreDifference = (playerMatchScore - opponentMatchScore).abs();
      stats.totalLosingScoreDifference += scoreDifference;
    }
  }

  /// Helper per analizzare la stringa final_score per i giochi di carte.
  Map<String, int> _parseCardGameScores(String finalScoreString) {
    final Map<String, int> scores = {};
    final parts = finalScoreString.split(', ');
    for (var part in parts) {
      final subParts = part.split(':');
      if (subParts.length == 2) {
        final String idOrTeam = subParts[0];
        final int? score = int.tryParse(subParts[1]);
        if (score != null) {
          scores[idOrTeam] = score;
        }
      }
    }
    return scores;
  }

  /// Calcola il ranking del giocatore per uno sport specifico.
  int _getPlayerRank(String playerId, String sportKey, List<Map<String, dynamic>> allPlayers) {
    final List<Map<String, dynamic>> playersInSport = allPlayers.where((player) {
      final sportDetails = player['sport_details'] as Map<String, dynamic>?;
      return sportDetails != null && sportDetails.containsKey(sportKey);
    }).toList();

    playersInSport.sort((a, b) {
      final eloA = (a['sport_details']?[sportKey]?['punteggio'] ?? 500) as int;
      final eloB = (b['sport_details']?[sportKey]?['punteggio'] ?? 500) as int;
      return eloB.compareTo(eloA);
    });

    for (int i = 0; i < playersInSport.length; i++) {
      if (playersInSport[i]['id'] == playerId) {
        return i + 1;
      }
    }
    return 0; // Se il giocatore non ha un punteggio per questo sport, non ha un rank
  }
}
