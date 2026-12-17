import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart'; // Import per Firestore
import 'package:flutter/foundation.dart';
import '../../models/match_data.dart'; // Assicurati che questo percorso sia corretto
import '../../utils/elo_calculator.dart'; // Assicurati che questo percorso sia corretto
import '../../services/player_service.dart'; // Importa PlayerService

/// Classe utility per la generazione delle quote di scommessa.
/// Le quote sono basate sulla differenza di punteggio Elo degli sfidanti
/// e sullo storico delle partite tra i due, con peso maggiore per le partite più recenti.
class BettingOddsGenerator {
  // Variabili di configurazione che verranno caricate da Firebase
  static double houseEdgePercentage = 0.05; // Default iniziale
  static double historicalEloAdjustment = 50.0; // Default iniziale
  static double recencyDecayFactor = 0.05; // Default iniziale

  // Flag per indicare se la configurazione è stata caricata
  static bool _configLoaded = false;
  // Flag per indicare se la configurazione è stata caricata con successo da Firebase
  static bool _hasLoadedConfigSuccessfully = false;
  // Future per gestire il caricamento asincrono della configurazione
  static Future<void>? _loadingConfig;

  /// Carica le variabili di configurazione dal server Firebase.
  /// Questo metodo dovrebbe essere chiamato una volta all'avvio dell'applicazione
  /// o prima di generare le quote per la prima volta.
  static Future<void> _loadConfigFromFirebase() async {
    if (_configLoaded) {
      return; // Configurazione già caricata
    }
    if (_loadingConfig != null) {
      return _loadingConfig; // Attendi il caricamento in corso
    }

    // Corretto il percorso: ora legge da 'banco/stats'
    _loadingConfig = FirebaseFirestore.instance.collection('banco').doc('stats').get().then((doc) {
      if (doc.exists) {
        final data = doc.data();
        if (data != null) {
          houseEdgePercentage = (data['houseEdgePercentage'] as num?)?.toDouble() ?? 0.50;
          historicalEloAdjustment = (data['historicalEloAdjustment'] as num?)?.toDouble() ?? 50.0;
          recencyDecayFactor = (data['recencyDecayFactor'] as num?)?.toDouble() ?? 0.05;
          _hasLoadedConfigSuccessfully = true; // Configurazione caricata con successo
          if (kDebugMode) {
            print('Configurazione quote caricata da Firebase:');
          }
          if (kDebugMode) {
            print('  houseEdgePercentage: $houseEdgePercentage');
          }
          if (kDebugMode) {
            print('  historicalEloAdjustment: $historicalEloAdjustment');
          }
          if (kDebugMode) {
            print('  recencyDecayFactor: $recencyDecayFactor');
          }
        } else {
          _hasLoadedConfigSuccessfully = false; // Dati nulli nel documento
        }
      } else {
        _hasLoadedConfigSuccessfully = false; // Documento non trovato
        if (kDebugMode) {
          print('Documento "banco/stats" non trovato su Firebase. Verranno usati i valori di default per le quote.');
        }
      }
      _configLoaded = true;
      _loadingConfig = null; // Reset per future ricariche se necessario
    }).catchError((e) {
      _hasLoadedConfigSuccessfully = false; // Errore durante il caricamento
      if (kDebugMode) {
        print('Errore durante il caricamento della configurazione da Firebase: $e');
      }
      _configLoaded = true; // Considera caricato per evitare tentativi infiniti in caso di errore
      _loadingConfig = null;
    });

    return _loadingConfig;
  }

  /// Genera le quote per una partita 1 contro 1, basandosi sui punteggi Elo
  /// dei giocatori e sullo storico delle partite dirette tra i due.
  ///
  /// [player1]: Dati del Giocatore 1 (mappa con 'id' e 'sport_details').
  /// [player2]: Dati del Giocatore 2.
  /// [currentSport]: Lo sport corrente (es. 'ping-pong', 'tennis').
  ///
  /// Restituisce una mappa con le quote per 'Player1' e 'Player2'.
  /// Restituisce quote 0.0 se lo storico delle partite rilevanti è inferiore a 5
  /// o se la configurazione delle quote non è stata caricata con successo.
  static Future<Map<String, double>> generateOdds(
      Map<String, dynamic> player1,
      Map<String, dynamic> player2,
      String currentSport) async {

    // Assicurati che la configurazione sia caricata prima di generare le quote
    await _loadConfigFromFirebase();

    // Se la configurazione non è stata caricata con successo, restituisci quote 0.0
    if (!_hasLoadedConfigSuccessfully) {
      if (kDebugMode) {
        print('Configurazione quote non caricata con successo. Restituisco 0.0.');
      }
      return {'Player1': 0.0, 'Player2': 0.0};
    }

    // Recupera i dati dei giocatori e delle partite tramite PlayerService
    final PlayerService playerService = PlayerService();
    final List<Map<String, dynamic>> allPlayersData = await playerService.getAllPlayersStream().first;
    final List<MatchData> allMatches = (await playerService.getAllMatchesStream().first)
        .map((matchMap) => MatchData.fromJson(matchMap))
        .toList();

    // Mappa gli ID dei giocatori ai loro punteggi Elo attuali per un lookup facile
    final Map<String, int> currentScoresMap = {};
    for (var p in allPlayersData) {
      currentScoresMap[p['id']] = (p['sport_details']?[currentSport.toLowerCase()]?['punteggio'] ?? 500) as int;
    }

    // Ottieni i punteggi Elo attuali dei due giocatori
    double eloPlayer1 = (currentScoresMap[player1['id']] ?? 500).toDouble();
    double eloPlayer2 = (currentScoresMap[player2['id']] ?? 500).toDouble();

    // Calcola il fattore di dominanza storico tra i due giocatori e il conteggio delle partite rilevanti
    final (historicalDominanceFactor, relevantMatchCount) = _calculateHistoricalDominance(
        player1['id'] as String,
        player2['id'] as String,
        allMatches,
        currentSport);

    if (kDebugMode) {
      print('DEBUG: Relevant match count for historical dominance: $relevantMatchCount');
    }

    // Se lo storico è inferiore a 5 partite, restituisci quote 0.0
    if (relevantMatchCount < 5) {
      if (kDebugMode) {
        print('Storico insufficiente (< 5 partite) per generare quote. Restituisco 0.0.');
      }
      return {'Player1': 0.0, 'Player2': 0.0};
    }

    // Applica il fattore storico per aggiustare l'Elo effettivo dei giocatori
    // Un fattore positivo aumenta l'Elo effettivo del Giocatore 1 e diminuisce quello del Giocatore 2.
    // Un fattore negativo fa il contrario.
    double effectiveRatingPlayer1 = eloPlayer1 + (historicalDominanceFactor * historicalEloAdjustment);
    double effectiveRatingPlayer2 = eloPlayer2 - (historicalDominanceFactor * historicalEloAdjustment);

    // Calcola la probabilità di vittoria del Giocatore 1 basata sull'Elo effettivo aggiustato
    double probPlayer1Win = EloCalculator.calculateExpectedScore(effectiveRatingPlayer1.round(), effectiveRatingPlayer2.round());
    // La probabilità di vittoria del Giocatore 2 è il complemento
    double probPlayer2Win = 1.0 - probPlayer1Win;

    // Converti le probabilità in quote (Odds = 1 / Probabilità)
    double oddsPlayer1 = (1.0 / probPlayer1Win);
    double oddsPlayer2 = (1.0 / probPlayer2Win);

    // Applica il margine della casa riducendo le quote (meno favorevole per l'utente)
    oddsPlayer1 = oddsPlayer1 * (1.0 - houseEdgePercentage);
    oddsPlayer2 = oddsPlayer2 * (1.0 - houseEdgePercentage);

    // Assicurati che le quote non siano inferiori a un valore minimo sensato (es. 1.01)
    oddsPlayer1 = math.max(1.01, oddsPlayer1);
    oddsPlayer2 = math.max(1.01, oddsPlayer2);

    // Restituisci le quote arrotondate a due cifre decimali
    return {
      'Player1': double.parse(oddsPlayer1.toStringAsFixed(2)),
      'Player2': double.parse(oddsPlayer2.toStringAsFixed(2)),
    };
  }

  /// Funzione d'esempio per aggiornare quote se serve modificarle in base a eventi.
  static Map<String, double> updateOdds(
      Map<String, double> currentOdds, String player, double newOdd) {
    return {
      ...currentOdds,
      player: newOdd,
    };
  }

  /// Calcola un fattore di dominanza storico basato sulle partite passate 1 contro 1.
  ///
  /// [player1Id]: ID del Giocatore 1.
  /// [player2Id]: ID del Giocatore 2.
  /// [allMatches]: Tutte le partite storiche.
  /// [sport]: Lo sport per cui filtrare le partite.
  ///
  /// Restituisce un record `(double dominanceFactor, int matchCount)`, dove
  /// `dominanceFactor` è un valore tra -1.0 e 1.0 (positivo per Giocatore 1, negativo per Giocatore 2)
  /// e `matchCount` è il numero di partite rilevanti trovate.
  static (double, int) _calculateHistoricalDominance( // Modificato il tipo di ritorno
      String player1Id,
      String player2Id,
      List<MatchData> allMatches,
      String sport) {
    double weightedWinsPlayer1 = 0.0;
    double weightedWinsPlayer2 = 0.0;
    double totalWeight = 0.0;
    int relevantMatchCount = 0; // Contatore per le partite rilevanti

    if (kDebugMode) {
      print('--- Inizio calcolo dominanza storica per $player1Id vs $player2Id in $sport ---');
      print('Numero totale di partite disponibili: ${allMatches.length}');
    }

    for (var match in allMatches) {
      // Modificato per non accedere a match.id direttamente, evitando l'errore
      if (kDebugMode) {
        print('Analizzo partita: Sport: ${match.sport}, Tipo: ${match.type}, Team1: ${match.team1}, Team2: ${match.team2}');
      }

      // Filtra per lo sport corrente e per partite di tipo 'singolo'
      if (match.sport != sport || match.type != 'singolo') {
        if (kDebugMode) {
          print('  -> Partita non rilevante per sport o tipo (non singolo). Salto.');
        }
        continue;
      }

      // Controlla se la partita coinvolge esattamente i due giocatori
      bool player1InTeam1 = match.team1.contains(player1Id) && match.team1.length == 1;
      bool player2InTeam2 = match.team2.contains(player2Id) && match.team2.length == 1;

      bool player2InTeam1 = match.team1.contains(player2Id) && match.team1.length == 1;
      bool player1InTeam2 = match.team2.contains(player1Id) && match.team2.length == 1;

      bool isMatchRelevant = (player1InTeam1 && player2InTeam2) || (player2InTeam1 && player1InTeam2);

      if (kDebugMode) {
        print('  Controlli giocatori: P1 in T1: $player1InTeam1, P2 in T2: $player2InTeam2, P2 in T1: $player2InTeam1, P1 in T2: $player1InTeam2');
        print('  -> La partita è rilevante per i due giocatori? $isMatchRelevant');
      }

      if (!isMatchRelevant) { // La partita non è rilevante per questi due giocatori
        if (kDebugMode) {
          print('  -> Partita non è uno scontro diretto 1v1 tra $player1Id e $player2Id. Salto.');
        }
        continue;
      }

      relevantMatchCount++; // Incrementa il contatore delle partite rilevanti
      if (kDebugMode) {
        print('  Partita rilevante trovata! Conteggio attuale: $relevantMatchCount');
      }

      // Calcola il peso della partita in base alla sua recenza
      DateTime matchDate = DateTime.parse(match.date);
      int daysSinceMatch = DateTime.now().difference(matchDate).inDays;
      double weight = math.exp(-recencyDecayFactor * daysSinceMatch); // Decadimento esponenziale
      if (kDebugMode) {
        print('  Data partita: ${match.date}, Giorni trascorsi: $daysSinceMatch, Peso: ${weight.toStringAsFixed(4)}');
      }

      totalWeight += weight;

      // Aggiorna i conteggi delle vittorie ponderate
      if (player1InTeam1 && player2InTeam2) {
        if (match.winner == 'Team1') { // Il Giocatore 1 (era Team1) ha vinto
          weightedWinsPlayer1 += weight;
          if (kDebugMode) {
            print('  $player1Id (Team1) ha vinto. weightedWinsPlayer1: ${weightedWinsPlayer1.toStringAsFixed(2)}');
          }
        } else if (match.winner == 'Team2') { // Il Giocatore 2 (era Team2) ha vinto
          weightedWinsPlayer2 += weight;
          if (kDebugMode) {
            print('  $player2Id (Team2) ha vinto. weightedWinsPlayer2: ${weightedWinsPlayer2.toStringAsFixed(2)}');
          }
        }
      } else if (player2InTeam1 && player1InTeam2) {
        // In questo caso, il Giocatore 2 era Team1 e il Giocatore 1 era Team2
        if (match.winner == 'Team1') { // Il Giocatore 2 (era Team1) ha vinto
          weightedWinsPlayer2 += weight;
          if (kDebugMode) {
            print('  $player2Id (Team1) ha vinto. weightedWinsPlayer2: ${weightedWinsPlayer2.toStringAsFixed(2)}');
          }
        } else if (match.winner == 'Team2') { // Il Giocatore 1 (era Team2) ha vinto
          weightedWinsPlayer1 += weight;
          if (kDebugMode) {
            print('  $player1Id (Team2) ha vinto. weightedWinsPlayer1: ${weightedWinsPlayer1.toStringAsFixed(2)}');
          }
        }
      }
    }

    if (totalWeight == 0) {
      if (kDebugMode) {
        print('--- Fine calcolo dominanza storica: Nessun peso totale, restituisco (0.0, $relevantMatchCount) ---');
      }
      return (0.0, relevantMatchCount); // Nessuna partita storica rilevante
    }

    // Restituisce il fattore di dominanza normalizzato tra -1.0 e 1.0 e il conteggio
    final double dominanceFactor = (weightedWinsPlayer1 - weightedWinsPlayer2) / totalWeight;
    if (kDebugMode) {
      print('--- Fine calcolo dominanza storica: Fattore Dominanza: ${dominanceFactor.toStringAsFixed(2)}, Partite Rilevanti: $relevantMatchCount ---');
    }
    return (dominanceFactor, relevantMatchCount);
  }
}
