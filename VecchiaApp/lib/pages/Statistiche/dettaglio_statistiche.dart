import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

// Importa i temi e i servizi
import 'package:sportify/config/app_theme.dart';
import 'package:sportify/services/player_service.dart';

// Importa i modelli e i widget necessari
import 'package:sportify/models/player_stats.dart'; // Importa il modello PlayerStats aggiornato
import 'package:sportify/models/elo_history_point.dart'; // Importa EloHistoryPoint
import 'package:sportify/widgets/elo_history_chart.dart'; // Importa il widget EloHistoryChart
import 'package:sportify/utils/enum.dart'; // Importa il tuo file enums.dart
import 'package:sportify/widgets/spidergram_chart.dart'; // Importa il widget SpidergramChart

class DettaglioStatisticheGiocatorePage extends StatefulWidget {
  final String playerId;
  final String selectedSport; // Chiave Firestore dello sport o del gioco di carte

  const DettaglioStatisticheGiocatorePage({
    super.key,
    required this.playerId,
    required this.selectedSport,
  });

  @override
  State<DettaglioStatisticheGiocatorePage> createState() => _DettaglioStatisticheGiocatorePageState();
}

class _DettaglioStatisticheGiocatorePageState extends State<DettaglioStatisticheGiocatorePage> {
  final PlayerService _playerService = PlayerService();

  Map<String, dynamic>? _currentPlayerData;
  // Mappa delle statistiche per sport, chiave: stringa Firestore (es. 'tennis', 'scopa')
  Map<String, PlayerStats> _playerStatsBySport = {}; 
  
  // Chiave Firestore dello sport/gioco di carte attualmente selezionato per la visualizzazione
  late String _currentActiveSportKey; 
  
  List<EloHistoryPoint> _eloHistory = []; // La cronologia Elo sarà ancora ricostruita qui

  StreamSubscription<List<Map<String, dynamic>>>? _playersSubscription;
  StreamSubscription<List<Map<String, dynamic>>>? _matchesSubscription;

  List<Map<String, dynamic>>? _lastAllPlayersData;
  List<Map<String, dynamic>>? _lastAllMatchesData;

  // Lista dei giochi di carte disponibili (derivata dall'enum CardGame)
  late final List<CardGame> _cardGames;

  @override
  void initState() {
    super.initState();

    _cardGames = CardGame.values;

    // Determina la chiave iniziale dello sport/gioco di carte da visualizzare
    if (widget.selectedSport.toLowerCase() == getSportFirestoreKey(Sport.carte) && _cardGames.isNotEmpty) {
      _currentActiveSportKey = getCardGameFirestoreKey(_cardGames.first);
    } else {
      _currentActiveSportKey = widget.selectedSport.toLowerCase();
    }

    _listenToDataStreams();
  }

  /// Ascolta gli stream di tutti i giocatori e di tutte le partite.
  /// Aggiorna i dati locali e popola le statistiche quando i dati cambiano.
  void _listenToDataStreams() {
    _playersSubscription = _playerService.getAllPlayersStream().listen((players) {
      _lastAllPlayersData = players;
      _populatePlayerStatsAndDisplay();
    }, onError: (error) {
      if (kDebugMode) debugPrint('Errore nello stream di tutti i giocatori: $error');
    });

    // Lo stream delle partite è ancora necessario per ricostruire la cronologia Elo
    _matchesSubscription = _playerService.getAllMatchesStream().listen((matches) {
      _lastAllMatchesData = matches;
      _populatePlayerStatsAndDisplay();
    }, onError: (error) {
      if (kDebugMode) debugPrint('Errore nello stream di tutte le partite: $error');
    });
  }

  /// Metodo principale per popolare e aggiornare le statistiche del giocatore
  /// leggendo i dati pre-calcolati da Firestore.
  void _populatePlayerStatsAndDisplay() {
    if (_lastAllPlayersData == null || _lastAllMatchesData == null) {
      return; // Attendi che entrambi gli stream abbiano fornito i dati
    }

    _currentPlayerData = _lastAllPlayersData!.firstWhere(
      (p) => p['id'] == widget.playerId,
      orElse: () => {}, // Restituisce una mappa vuota se non trovato
    );

    if (_currentPlayerData == null || _currentPlayerData!.isEmpty) {
      if (kDebugMode) debugPrint('Dati giocatore non trovati per ID: ${widget.playerId}');
      setState(() {
        _playerStatsBySport.clear();
        _eloHistory.clear();
      });
      return;
    }

    final String playerName = '${_currentPlayerData!['nome']} ${_currentPlayerData!['cognome']}'.trim();
    final Map<String, dynamic> rawSportDetails = (_currentPlayerData!['sport_details'] as Map<String, dynamic>?) ?? {};
    
    Map<String, PlayerStats> newPlayerStatsBySport = {};
    for (var entry in rawSportDetails.entries) {
      final String sportKey = entry.key;
      final Map<String, dynamic> sportData = (entry.value as Map<String, dynamic>?) ?? {};
      
      // Crea PlayerStats usando il factory constructor che legge i dati pre-calcolati
      final PlayerStats stats = PlayerStats.fromFirestore(widget.playerId, playerName, sportData);
      newPlayerStatsBySport[sportKey] = stats;
    }

    _playerStatsBySport = newPlayerStatsBySport;
    
    // Assicurati che _currentActiveSportKey sia ancora valido
    if (!_playerStatsBySport.containsKey(_currentActiveSportKey) && _playerStatsBySport.isNotEmpty) {
      _currentActiveSportKey = _playerStatsBySport.keys.first;
    } else if (_playerStatsBySport.isEmpty) {
      _currentActiveSportKey = widget.selectedSport.toLowerCase() == getSportFirestoreKey(Sport.carte) && _cardGames.isNotEmpty
          ? getCardGameFirestoreKey(_cardGames.first)
          : widget.selectedSport.toLowerCase();
    }

    // Ricostruisci la cronologia Elo solo per lo sport attualmente selezionato
    _reconstructEloHistoryForSelectedSport();

    setState(() {});
  }

  /// Ricostruisce la cronologia Elo per lo sport selezionato (max 50 partite).
  void _reconstructEloHistoryForSelectedSport() {
    if (_lastAllPlayersData == null || _lastAllMatchesData == null || _currentPlayerData == null) {
      return;
    }

    final String sportKey = _currentActiveSportKey;

    final Map<String, dynamic> rawSportDetails = (_currentPlayerData!['sport_details'] as Map<String, dynamic>?) ?? {};
    final Map<String, Map<String, dynamic>> parsedSportDetails = rawSportDetails.map(
      (key, value) => MapEntry(key, (value as Map<String, dynamic>?) ?? {}),
    );

    final Player player = Player(
      id: widget.playerId,
      name: '${_currentPlayerData!['nome']} ${_currentPlayerData!['cognome']}'.trim(),
      sportsDetails: parsedSportDetails,
    );

    final List<MatchEntry> allParsedMatches = _lastAllMatchesData!
        .map((j) => MatchEntry.fromJson(j))
        .toList();

    List<EloHistoryPoint> hist = EloHistoryManager.getPlayerSportEloHistory(
      player: player,
      sport: sportKey,
      allMatches: allParsedMatches,
      includeMatchesWherePlayerDidNotPlay: false,
    );

    if (hist.length > 50) {
      hist = hist.sublist(hist.length - 50);
    }

    _eloHistory = hist;
  }

  @override
  void dispose() {
    _playersSubscription?.cancel();
    _matchesSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_currentPlayerData == null || _playerStatsBySport.isEmpty) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Caricamento Statistiche...', style: TextStyle(color: AppColors.white)),
          iconTheme: const IconThemeData(color: AppColors.white),
          backgroundColor: AppColors.darkBlueVariant,
          toolbarHeight: 60,
        ),
        body: const Center(child: CircularProgressIndicator(color: AppColors.azure)),
      );
    }

    final String playerName = '${_currentPlayerData!['nome']} ${_currentPlayerData!['cognome']}'.trim();
    final PlayerStats? selectedSportStats = _playerStatsBySport[_currentActiveSportKey];

    final String currentSportDisplayName = getSportDisplayString(_currentActiveSportKey);

    final List<String> availableSportKeys = _playerStatsBySport.keys.toList();
    availableSportKeys.sort((a, b) {
      final bool isACardGame = getCardGameFromFirestoreKey(a) != null;
      final bool isBCardGame = getCardGameFromFirestoreKey(b) != null;

      if (isACardGame && !isBCardGame) return 1;
      if (!isACardGame && isBCardGame) return -1;
      return a.compareTo(b);
    });

    // Calcola i valori massimi per lo spidergramma basandosi sui dati disponibili
    double maxAttackRatingValue = 0.0;
    double maxDefenseRatingValue = 0.0;
    int maxGamesPlayedValue = 0;

    if (_playerStatsBySport.isNotEmpty) {
      // Filtra solo le statistiche che hanno senso per il calcolo dei massimi (es. gamesPlayed > 0)
      final relevantStats = _playerStatsBySport.values.where((s) => s.gamesPlayed > 0).toList();
      if (relevantStats.isNotEmpty) {
        maxAttackRatingValue = relevantStats.map((s) => s.attackRating).reduce((a, b) => a > b ? a : b);
        maxDefenseRatingValue = relevantStats.map((s) => s.defenseRating).reduce((a, b) => a > b ? a : b);
        maxGamesPlayedValue = relevantStats.map((s) => s.gamesPlayed).reduce((a, b) => a > b ? a : b);
      }
    }
    // Assicurati che i valori massimi non siano zero per evitare divisioni per zero nel grafico
    if (maxAttackRatingValue == 0) maxAttackRatingValue = 1.0;
    if (maxDefenseRatingValue == 0) maxDefenseRatingValue = 1.0;
    if (maxGamesPlayedValue == 0) maxGamesPlayedValue = 1;


    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Statistiche personali',
          style: TextStyle(color: AppColors.white),
        ),
        backgroundColor: AppColors.darkBlue,
        iconTheme: const IconThemeData(color: AppColors.white),
      ),
      body: Container(
        decoration: const BoxDecoration(
          color: AppColors.darkGrey,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        playerName,
                        style: const TextStyle(
                          color: AppColors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const Text(
                'Seleziona Sport:',
                style: TextStyle(
                  color: AppColors.lightBlue,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              Center(
                child: SizedBox(
                  height: 120,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: availableSportKeys.length,
                    itemBuilder: (context, index) {
                      final String sportKey = availableSportKeys[index];
                      final bool isSelected = _currentActiveSportKey == sportKey;
                      final PlayerStats? stats = _playerStatsBySport[sportKey];

                      if (stats == null) {
                        return const SizedBox.shrink(); // Non mostrare se non ci sono stats
                      }

                      return GestureDetector(
                        onTap: () {
                          setState(() {
                            _currentActiveSportKey = sportKey;
                            // Non ricalcolare tutto, solo la cronologia
                            _reconstructEloHistoryForSelectedSport(); 
                          });
                        },
                        child: Card(
                          color: isSelected ? AppColors.azure : AppColors.darkBlueVariant,
                          margin: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
                          elevation: isSelected ? 12 : 6,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15.0),
                            side: isSelected ? const BorderSide(color: AppColors.gold, width: 2.0) : BorderSide.none,
                          ),
                          child: SizedBox(
                            width: 100,
                            height: 100,
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.all(8.0),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(getSportIcon(sportKey), color: isSelected ? AppColors.black : AppColors.white, size: 28),
                                    const SizedBox(height: 4),
                                    Text(
                                      getSportDisplayString(sportKey), // Usa la funzione per il display name
                                      style: TextStyle(
                                        color: isSelected ? AppColors.black : AppColors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Elo: ${stats.currentElo}',
                                      style: TextStyle(
                                        color: isSelected ? AppColors.black : AppColors.lightBlue,
                                        fontSize: 12,
                                      ),
                                    ),
                                    Text(
                                      '#${stats.rank}',
                                      style: TextStyle(
                                        color: isSelected ? AppColors.black : AppColors.gold,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 20),
              if (selectedSportStats != null)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Statistiche per $currentSportDisplayName:',
                      style: const TextStyle(
                        color: AppColors.lightBlue,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Card(
                      color: AppColors.darkBlueVariant,
                      margin: const EdgeInsets.symmetric(vertical: 8.0),
                      elevation: 8,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15.0)),
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildStatRow('Partite Giocate (Dedizione):', selectedSportStats.gamesPlayed.toString()),
                            _buildStatRow('Vittorie:', selectedSportStats.wins.toString()),
                            _buildStatRow('Vittorie Decisive:', selectedSportStats.decisiveWins.toString()),
                            _buildStatRow('Punti Fatti:', selectedSportStats.totalPointsScored.toString()),
                            _buildStatRow('Punti Subiti:', selectedSportStats.totalPointsConceded.toString()),
                            _buildStatRow('Tasso Vittorie (Forza):', '${(selectedSportStats.winRate * 100).toStringAsFixed(1)}%'),
                            _buildStatRow('Tasso Vittorie Decisive (Decisività):', '${(selectedSportStats.decisiveWinRate * 100).toStringAsFixed(1)}%'),
                            _buildStatRow('Rating Attacco:', selectedSportStats.attackRating.toStringAsFixed(2)),
                            _buildStatRow('Rating Difesa:', selectedSportStats.defenseRating.toStringAsFixed(2)),
                            _buildStatRow('Elo Attuale:', selectedSportStats.currentElo.toString()),
                            _buildStatRow('Rank:', '#${selectedSportStats.rank.toString()}'),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Spidergramma:',
                      style: TextStyle(
                        color: AppColors.lightBlue,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    // Spidergramma racchiuso in una Card
                    Card(
                      color: AppColors.darkBlueVariant,
                      margin: const EdgeInsets.symmetric(vertical: 8.0),
                      elevation: 8,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15.0)),
                      child: Padding(
                        padding: const EdgeInsets.only(top: 30.0, bottom: 10.0, left: 8.0, right: 8.0),
                        child: Center(
                          child: RepaintBoundary(
                            child: SizedBox(
                              width: 250, // Aumentato leggermente per chiarezza
                              height: 250,
                              child: SpidergramChart(
                                stats: selectedSportStats,
                                maxWinRate: 1.0,
                                maxAttackRating: maxAttackRatingValue,
                                maxDefenseRating: maxDefenseRatingValue,
                                maxGamesPlayed: maxGamesPlayedValue.toDouble(),
                                maxDecisiveWinRate: 1.0,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Storico Elo:',
                      style: TextStyle(
                        color: AppColors.lightBlue,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: Card(
                        color: AppColors.darkBlueVariant,
                        margin: const EdgeInsets.symmetric(vertical: 8.0),
                        elevation: 8,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15.0)),
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: SizedBox(
                            height: 200,
                            child: UserEloHistoryChart(
                              history: _eloHistory,
                              animate: true,
                              smooth: true,
                              showGridY: true,
                              referenceLines: const [500, 1000, 1500],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              else
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Text(
                      'Nessuna statistica dettagliata disponibile per $currentSportDisplayName.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.white, fontSize: 16),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(color: AppColors.white.withOpacity(0.8), fontSize: 16),
          ),
          Text(
            value,
            style: const TextStyle(color: AppColors.white, fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}
