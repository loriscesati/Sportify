import 'dart:async';
import 'package:flutter/material.dart';

import '../../config/app_theme.dart';
import '../../models/player_stats.dart';
import '../../widgets/spidergram_chart.dart';
import './dettaglio_statistiche.dart';
import '../../services/player_service.dart'; // Importa PlayerService
import '../../utils/enum.dart'; // Importa il file enum.dart

// ==========================
// Pagina principale
// ==========================

class StatisticheGiocatoriPage extends StatefulWidget {
  final String selectedSport; // "ping-pong", "tennis", "calcetto", "carte"

  const StatisticheGiocatoriPage({super.key, required this.selectedSport});

  @override
  State<StatisticheGiocatoriPage> createState() => _StatisticheGiocatoriPageState();
}

class _StatisticheGiocatoriPageState extends State<StatisticheGiocatoriPage> {
  final PlayerService _playerService = PlayerService();
  StreamSubscription<List<Map<String, dynamic>>>? _playersSubscription;
  List<Map<String, dynamic>> _allPlayersData = [];

  // Lista dei giochi di carte disponibili (derivata dall'enum CardGame)
  late final List<CardGame> _cardGames;
  
  // Gioco di carte selezionato quando widget.selectedSport è 'carte'
  String? _currentActiveSportKey; // Chiave Firestore dello sport/gioco di carte attivo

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

    _playersSubscription = _playerService.getAllPlayersStream().listen((players) {
      setState(() {
        _allPlayersData = players;
      });
    });
  }

  @override
  void dispose() {
    _playersSubscription?.cancel();
    super.dispose();
  }

  // ==========================
  // UI
  // ==========================
  @override
  Widget build(BuildContext context) {
    // Determina il nome da visualizzare nell'AppBar
    final String appBarTitle = widget.selectedSport.toLowerCase() == getSportFirestoreKey(Sport.carte) && _currentActiveSportKey != null
        ? getCardGameDisplayName(getCardGameFromFirestoreKey(_currentActiveSportKey!)!)
        : getSportDisplayString(widget.selectedSport);

    // Filtra e ordina le statistiche in base allo sport/gioco di carte attivo
    final List<PlayerStats> sortedStats = _allPlayersData
        .map((playerData) {
          final String playerId = playerData['id'] as String;
          final String playerName = '${playerData['nome']} ${playerData['cognome']}'.trim();
          final Map<String, dynamic> sportDetails = (playerData['sport_details'] as Map<String, dynamic>?) ?? {};
          final Map<String, dynamic> currentSportData = (sportDetails[_currentActiveSportKey] as Map<String, dynamic>?) ?? {};
          
          return PlayerStats.fromFirestore(playerId, playerName, currentSportData);
        })
        .where((stats) => stats.gamesPlayed > 0) // Mostra solo giocatori che hanno giocato partite in questo sport
        .toList()
        ..sort((a, b) => b.currentElo.compareTo(a.currentElo));


    // Calcola i valori massimi per lo spidergramma basandosi sui dati disponibili
    double maxAttackRatingValue = 0.0;
    double maxDefenseRatingValue = 0.0;
    int maxGamesPlayedValue = 0;

    if (sortedStats.isNotEmpty) {
      maxAttackRatingValue = sortedStats.map((s) => s.attackRating).reduce((a, b) => a > b ? a : b);
      maxDefenseRatingValue = sortedStats.map((s) => s.defenseRating).reduce((a, b) => a > b ? a : b);
      maxGamesPlayedValue = sortedStats.map((s) => s.gamesPlayed).reduce((a, b) => a > b ? a : b);
    }
    // Assicurati che i valori massimi non siano zero per evitare divisioni per zero nel grafico
    if (maxAttackRatingValue == 0) maxAttackRatingValue = 1.0;
    if (maxDefenseRatingValue == 0) maxDefenseRatingValue = 1.0;
    if (maxGamesPlayedValue == 0) maxGamesPlayedValue = 1;


    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(color: AppColors.darkGrey),
        child: Column(
          children: [
            AppBar(
              title: Text('Statistiche $appBarTitle', style: const TextStyle(color: AppColors.white)),
              backgroundColor: AppColors.darkBlue,
              toolbarHeight: 60,
              iconTheme: const IconThemeData(color: AppColors.white),
            ),
            // Dropdown per la selezione del gioco di carte se lo sport è 'carte'
            if (widget.selectedSport.toLowerCase() == getSportFirestoreKey(Sport.carte))
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Seleziona il gioco di carte:',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.lightBlue),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>( // Usa String per la chiave Firestore
                      value: _currentActiveSportKey,
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: AppColors.black.withOpacity(0.7),
                        enabledBorder: OutlineInputBorder(
                          borderSide: const BorderSide(color: AppColors.lightBlue),
                          borderRadius: BorderRadius.circular(10.0),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderSide: const BorderSide(color: AppColors.azure),
                          borderRadius: BorderRadius.circular(10.0),
                        ),
                      ),
                      dropdownColor: AppColors.black,
                      style: const TextStyle(color: AppColors.white, fontSize: 16),
                      items: _cardGames.map((CardGame game) {
                        final String gameKey = getCardGameFirestoreKey(game);
                        return DropdownMenuItem<String>(
                          value: gameKey,
                          child: Text(getCardGameDisplayName(game), style: const TextStyle(color: AppColors.white)),
                        );
                      }).toList(),
                      onChanged: (String? newValue) {
                        setState(() {
                          _currentActiveSportKey = newValue!;
                        });
                      },
                    ),
                  ],
                ),
              ),
            Expanded(
              child: (_allPlayersData.isEmpty)
                  ? const Center(child: CircularProgressIndicator(color: AppColors.azure))
                  : (sortedStats.isEmpty)
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Text(
                              'Nessuna statistica disponibile per ${getSportDisplayString(_currentActiveSportKey!)}.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: AppColors.white, fontSize: 18),
                            ),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(16.0),
                          itemCount: sortedStats.length,
                          itemBuilder: (context, index) {
                            final stats = sortedStats[index];
                            return Card(
                              color: AppColors.darkBlueVariant,
                              margin: const EdgeInsets.symmetric(vertical: 8.0),
                              elevation: 8,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15.0)),
                              child: InkWell(
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => DettaglioStatisticheGiocatorePage(
                                        playerId: stats.playerId,
                                        selectedSport: _currentActiveSportKey!, // Passa la chiave Firestore dello sport/gioco di carte selezionato
                                      ),
                                    ),
                                  );
                                },
                                child: Padding(
                                  padding: const EdgeInsets.all(16.0),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              stats.playerName,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: AppColors.white,
                                                fontSize: 20,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Text(
                                            'Elo: ${stats.currentElo}',
                                            style: const TextStyle(
                                              color: AppColors.lightBlue,
                                              fontSize: 16,
                                              fontStyle: FontStyle.italic,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const Divider(color: AppColors.lightBlue, height: 20, thickness: 1),
                                      const SizedBox(height: 20),
                                      Center(
                                        child: RepaintBoundary(
                                          child: SizedBox(
                                            width: 200,
                                            height: 200,
                                            child: SpidergramChart(
                                              stats: stats,
                                              maxWinRate: 1.0,
                                              maxAttackRating: maxAttackRatingValue,
                                              maxDefenseRating: maxDefenseRatingValue,
                                              maxGamesPlayed: maxGamesPlayedValue.toDouble(),
                                              maxDecisiveWinRate: 1.0,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
