// lib/view_models/player_stats_view_model.dart

import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../services/player_service.dart';
import '../models/player_stats.dart';

/// ViewModel per gestire il calcolo e l'esposizione delle statistiche dei giocatori.
class PlayerStatsViewModel extends ChangeNotifier {
  final PlayerService _playerService = PlayerService();
  final String _selectedSportKey; // Lo sport per cui calcolare le statistiche

  // Mappe e variabili per i dati elaborati
  Map<String, String> _playerNamesMap = {}; // id -> nome
  Map<String, PlayerStats> _playerStatsMap = {}; // id -> stats

  // Massimi per normalizzazioni del radar chart
  double _maxGamesPlayed = 1.0;
  double _maxAttackRatingValue = 1.0;
  double _maxDefenseRatingValue = 1.0;

  // Stream Subscriptions
  StreamSubscription<List<Map<String, dynamic>>>? _playersSubscription;
  StreamSubscription<List<Map<String, dynamic>>>? _matchesSubscription;

  // Cache delle ultime emissioni degli stream (ora con getter pubblici)
  List<Map<String, dynamic>>? _lastPlayersData;
  List<Map<String, dynamic>>? _lastMatchesData;

  // Getter pubblici per accedere ai dati elaborati
  Map<String, PlayerStats> get playerStatsMap => _playerStatsMap;
  Map<String, String> get playerNamesMap => _playerNamesMap;
  double get maxGamesPlayed => _maxGamesPlayed;
  double get maxAttackRatingValue => _maxAttackRatingValue;
  double get maxDefenseRatingValue => _maxDefenseRatingValue;

  // Nuovi getter pubblici per i dati grezzi degli stream
  List<Map<String, dynamic>>? get lastPlayersData => _lastPlayersData;
  List<Map<String, dynamic>>? get lastMatchesData => _lastMatchesData;


  PlayerStatsViewModel(this._selectedSportKey) {
    _listenToPlayersAndMatches();
  }

  /// Inizializza l'ascolto degli stream di tutti i giocatori e delle partite per lo sport selezionato.
  void _listenToPlayersAndMatches() {
    _playersSubscription = _playerService.getAllPlayersStream().listen((players) {
      _lastPlayersData = players;
      _updateAllStats();
    }, onError: (e) => debugPrint('Errore stream giocatori in ViewModel: $e'));

    _matchesSubscription = _playerService
        .getMatchesBySportStream(_selectedSportKey)
        .listen((matches) {
      _lastMatchesData = matches;
      _updateAllStats();
    }, onError: (e) => debugPrint('Errore stream partite in ViewModel: $e'));
  }

  /// Helper per leggere valori da una mappa annidata in modo sicuro.
  T? _read<T>(Map m, List<Object> path) {
    dynamic cur = m;
    for (final p in path) {
      if (cur is Map && cur.containsKey(p)) {
        cur = cur[p];
      } else {
        return null;
      }
    }
    return cur is T ? cur : null;
  }

  /// Tenta di parsare una stringa in un intero.
  int? _tryInt(String s) => int.tryParse(s.trim());

  /// Normalizza separatori (":" -> "-") e spazi, poi estrae una coppia di interi.
  List<int>? _parsePair(String s) {
    final norm = s.replaceAll(':', '-').replaceAll(' ', '');
    final parts = norm.split('-');
    if (parts.length != 2) return null;
    final a = _tryInt(parts[0]);
    final b = _tryInt(parts[1]);
    if (a == null || b == null) return null;
    return [a, b];
  }

  /// Calcola e aggiorna tutte le statistiche dei giocatori per lo sport selezionato.
  /// Questo metodo viene chiamato ogni volta che i dati dei giocatori o delle partite cambiano.
  void _updateAllStats() {
    if (_lastPlayersData == null) return; // Attendi almeno i dati dei giocatori

    final Map<String, String> tempNamesMap = {};
    final Map<String, PlayerStats> tempStats = {};

    // 1) Inizializza le statistiche di base per tutti i giocatori
    for (final player in _lastPlayersData!) {
      final String id = player['id'] as String;
      final String nome = (player['nome'] as String?) ?? '';
      final String cognome = (player['cognome'] as String?) ?? '';
      final fullName = '$nome $cognome'.trim();
      tempNamesMap[id] = fullName.isEmpty ? 'Senza nome' : fullName;

      final sportKey = _selectedSportKey.toLowerCase();
      final int playerElo = _read<int>(player, ['sport_details', sportKey, 'punteggio']) ?? 500;
      tempStats[id] = PlayerStats(playerId: id, playerName: tempNamesMap[id]!, currentElo: playerElo);
    }

    // Reset dei massimi globali prima del ricalcolo
    double currentMaxGamesPlayed = 1.0;
    double currentMaxAttackRating = 1.0;
    double currentMaxDefenseRating = 1.0;

    // 2) Aggrega le partite e calcola le statistiche dettagliate per ogni giocatore
    if (_lastMatchesData != null) {
      for (final match in _lastMatchesData!) {
        final List<String> team1Ids = ((match['team1'] as List?) ?? []).cast<String>();
        final List<String> team2Ids = ((match['team2'] as List?) ?? []).cast<String>();
        final String winnerTeamKey = (match['winner'] as String?) ?? '';

        List<String> winnerIds;
        if (winnerTeamKey == 'Team1') {
          winnerIds = team1Ids;
        } else if (winnerTeamKey == 'Team2') {
          winnerIds = team2Ids;
        } else {
          winnerIds = const [];
        }

        final sport = _selectedSportKey.toLowerCase();

        // Processa la partita per ogni giocatore coinvolto
        for (final id in [...team1Ids, ...team2Ids]) {
          final PlayerStats? playerStats = tempStats[id];
          if (playerStats != null) {
            playerStats.gamesPlayed++;
            if (winnerIds.contains(id)) {
              playerStats.wins++;
            }

            _processMatchScoreForPlayer(playerStats, match, sport, team1Ids, team2Ids, winnerIds);
          }
        }
      }
    }

    // 3) Calcola i massimi globali basandosi sulle statistiche appena calcolate
    for (final stats in tempStats.values) {
      currentMaxGamesPlayed = math.max(currentMaxGamesPlayed, stats.gamesPlayed.toDouble());
      currentMaxAttackRating = math.max(currentMaxAttackRating, stats.attackRating);
      currentMaxDefenseRating = math.max(currentMaxDefenseRating, stats.defenseRating);
    }

    // 4) Aggiorna lo stato del ViewModel e notifica i listener
    _playerNamesMap = tempNamesMap;
    _playerStatsMap = Map.fromEntries(
      tempStats.entries.where((e) => e.value.gamesPlayed > 0),
    );
    _maxGamesPlayed = currentMaxGamesPlayed;
    _maxAttackRatingValue = currentMaxAttackRating;
    _maxDefenseRatingValue = currentMaxDefenseRating;

    notifyListeners(); // Notifica la UI che i dati sono cambiati
  }

  /// Processa il punteggio di una partita per calcolare punti fatti/subiti e vittorie decisive.
  void _processMatchScoreForPlayer(
    PlayerStats stats,
    Map<String, dynamic> match,
    String sportKey,
    List<String> team1Ids,
    List<String> team2Ids,
    List<String> winnerIds,
  ) {
    final String? finalScoreString = match['final_score'] as String?;
    if (finalScoreString == null || !finalScoreString.contains('-')) return;

    if (sportKey == 'ping-pong' || sportKey == 'pingpong' || sportKey == 'tabletennis') {
      final List<String> scores = finalScoreString.split('-');
      if (scores.length == 2) {
        final int? score1 = int.tryParse(scores[0]);
        final int? score2 = int.tryParse(scores[1]);

        if (score1 != null && score2 != null) {
          int playerTeamScore = team1Ids.contains(stats.playerId) ? score1 : score2;
          int opponentTeamScore = team1Ids.contains(stats.playerId) ? score2 : score1;

          stats.totalPointsScored += playerTeamScore;
          stats.totalPointsConceded += opponentTeamScore;

          if (winnerIds.contains(stats.playerId) && (playerTeamScore - opponentTeamScore).abs() > 3) {
            stats.decisiveWins++;
          }
        }
      }
    } else if (sportKey == 'tennis') {
      final raw = finalScoreString;
      final setTokens = raw.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty);

      int setsWonTeam1 = 0;
      int setsWonTeam2 = 0;

      for (final token in setTokens) {
        final pair = _parsePair(token);
        if (pair == null) continue;
        final score1 = pair[0];
        final score2 = pair[1];

        // Aggiorna i punti fatti/subiti per i giochi
        if (team1Ids.contains(stats.playerId)) {
          stats.totalPointsScored += score1; // giochi vinti
          stats.totalPointsConceded += score2; // giochi persi
        } else if (team2Ids.contains(stats.playerId)) {
          stats.totalPointsScored += score2;
          stats.totalPointsConceded += score1;
        }

        if (score1 > score2) {
          setsWonTeam1++;
        } else if (score2 > score1) {
          setsWonTeam2++;
        }
      }

      if (winnerIds.contains(stats.playerId)) {
        final winnerSets = (team1Ids.contains(stats.playerId)) ? setsWonTeam1 : setsWonTeam2;
        final loserSets = (team1Ids.contains(stats.playerId)) ? setsWonTeam2 : setsWonTeam1;
        if ((winnerSets - loserSets).abs() >= 2) {
          stats.decisiveWins++;
        }
      }
    }
    // Aggiungi qui la logica per altri sport se necessario
  }

  @override
  void dispose() {
    _playersSubscription?.cancel();
    _matchesSubscription?.cancel();
    super.dispose();
  }
}
