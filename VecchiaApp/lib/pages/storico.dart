import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/player_service.dart';
import '../../config/app_theme.dart';
import '../../utils/enum.dart'; // Importa il file enum.dart

class StoricoPartitePage extends StatefulWidget {
  final String selectedSport; // Parametro per lo sport selezionato (es. 'tennis', 'carte')

  const StoricoPartitePage({super.key, required this.selectedSport});

  @override
  State<StoricoPartitePage> createState() => _StoricoPartitePageState();
}

class _StoricoPartitePageState extends State<StoricoPartitePage> {
  final PlayerService _playerService = PlayerService();
  Map<String, String> _playerNamesMap = {}; // Mappa per memorizzare ID giocatore -> Nome completo
  StreamSubscription<List<Map<String, dynamic>>>? _playersSubscription; // Abbonamento allo stream dei giocatori

  // Lista dei giochi di carte disponibili (derivata dall'enum CardGame)
  late final List<CardGame> _cardGames;
  
  // Gioco di carte selezionato quando widget.selectedSport è 'carte'
  CardGame? _selectedCardGameSport;

  @override
  void initState() {
    super.initState();

    // Inizializza la lista dei giochi di carte dall'enum CardGame
    _cardGames = CardGame.values;
    
    // Se lo sport selezionato è 'carte', imposta il gioco di carte predefinito
    if (widget.selectedSport.toLowerCase() == getSportFirestoreKey(Sport.carte) && _cardGames.isNotEmpty) {
      _selectedCardGameSport = _cardGames.first;
    }

    // Ascolta lo stream di tutti i giocatori per costruire la mappa ID -> Nome
    _playersSubscription = _playerService.getAllPlayersStream().listen((players) {
      final Map<String, String> tempMap = {};
      for (var player in players) {
        final String id = player['id'] as String;
        final String nome = player['nome'] ?? '';
        final String cognome = player['cognome'] ?? '';
        tempMap[id] = '$nome $cognome'.trim(); // Combina nome e cognome
      }
      setState(() {
        _playerNamesMap = tempMap;
        debugPrint('Mappa giocatori popolata, numero giocatori: ${_playerNamesMap.length}');
        debugPrint('Contenuto _playerNamesMap: $_playerNamesMap');
      });
    }, onError: (error) {
      debugPrint('Errore nel caricamento dei giocatori: $error');
    });
  }

  @override
  void dispose() {
    _playersSubscription?.cancel(); // Annulla l'abbonamento quando il widget viene eliminato
    super.dispose();
  }

  // Funzione helper per ottenere il nome del giocatore dall'ID
  String _getPlayerName(String playerId) {
    // debugPrint('ID giocatore partita: $playerId'); // Rimuovi in produzione per evitare spam log
    final String name = _playerNamesMap[playerId] ?? 'ID: $playerId (Sconosciuto)';
    // debugPrint('Nome risolto per ID $playerId: $name'); // Rimuovi in produzione
    return name;
  }

  // Funzione helper per ottenere i nomi dei giocatori da una lista di ID
  String _getPlayersNames(List<dynamic> playerIds) {
    if (playerIds.isEmpty) {
      return 'Nessun Giocatore';
    }

    final List<String> names = [];
    for (var id in playerIds) {
      names.add(_getPlayerName(id.toString())); // Assicurati che l'ID sia una stringa
    }
    return names.join(', ');
  }


  @override
  Widget build(BuildContext context) {
    // Determina la chiave dello sport da usare per il ranking e il filtro delle partite
    final String currentFirestoreSportKey = widget.selectedSport.toLowerCase() == getSportFirestoreKey(Sport.carte) && _selectedCardGameSport != null
        ? getCardGameFirestoreKey(_selectedCardGameSport!)
        : widget.selectedSport.toLowerCase();

    // Determina il nome da visualizzare nell'AppBar
    final String appBarTitle = widget.selectedSport.toLowerCase() == getSportFirestoreKey(Sport.carte) && _selectedCardGameSport != null
        ? getCardGameDisplayName(_selectedCardGameSport!)
        : getSportDisplayString(widget.selectedSport);

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          color: AppColors.darkGrey, // Sfondo scuro per l'intera pagina
        ),
        child: Column(
          children: [
            AppBar(
              title: Text(
                'Storico $appBarTitle', 
                style: const TextStyle(color: AppColors.white),
              ),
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
                    DropdownButtonFormField<CardGame>(
                      value: _selectedCardGameSport,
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
                        return DropdownMenuItem<CardGame>(
                          value: game,
                          child: Text(getCardGameDisplayName(game), style: const TextStyle(color: AppColors.white)),
                        );
                      }).toList(),
                      onChanged: (CardGame? newValue) {
                        setState(() {
                          _selectedCardGameSport = newValue;
                        });
                      },
                    ),
                  ],
                ),
              ),
            Expanded(
              child: StreamBuilder<List<Map<String, dynamic>>>(
                stream: _playerService.getMatchesBySportStream(currentFirestoreSportKey),
                builder: (context, snapshot) {
                  // Mostra caricamento finché la mappa dei giocatori non è popolata E i dati delle partite non sono arrivati
                  if (snapshot.connectionState == ConnectionState.waiting || _playerNamesMap.isEmpty) {
                    return const Center(child: CircularProgressIndicator(color: AppColors.azure));
                  } else if (snapshot.hasError) {
                    debugPrint('Errore nello StreamBuilder per lo storico partite: ${snapshot.error}');
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Text(
                          'Errore nel caricamento dello storico partite: ${snapshot.error}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppColors.red, fontSize: 16),
                        ),
                      ),
                    );
                  } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Text(
                          'Nessuna partita disponibile per ${getSportDisplayString(currentFirestoreSportKey)}.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppColors.white, fontSize: 18),
                        ),
                      ),
                    );
                  } else {
                    List<Map<String, dynamic>> matches = snapshot.data!;

                    // Ordina le partite dalla più recente alla meno recente
                    matches.sort((a, b) {
                      final dateA = DateTime.tryParse(a['date'] ?? '') ?? DateTime(1900);
                      final dateB = DateTime.tryParse(b['date'] ?? '') ?? DateTime(1900);
                      return dateB.compareTo(dateA);
                    });

                    return ListView.builder(
                      padding: const EdgeInsets.all(16.0),
                      itemCount: matches.length,
                      itemBuilder: (context, index) {
                        final match = matches[index];
                        
                        final String matchDate = match['date'] ?? 'Data Sconosciuta';
                        final String type = match['type']?.toString() ?? 'Tipo Sconosciuto';
                        final String winnerIdentifier = match['winner'] ?? 'Sconosciuto';
                        final int eloDelta = match['eloDelta'] ?? 0;
                        final String finalScore = match['final_score'] ?? 'N/A'; // Ottieni il risultato finale come stringa

                        // Contenuto dinamico della card
                        Widget matchContent;

                        if (type == 'ffa') {
                          // Modalità Tutti contro tutti (FFA)
                          final String winnerName = _getPlayerName(winnerIdentifier);

                          final List<Widget> loserWidgets = [];
                          final List<dynamic> loserIds = match['team2'] ?? []; // team2 contiene gli ID dei perdenti in FFA
                          for (var id in loserIds) {
                            final String loserName = _getPlayerName(id.toString());
                            loserWidgets.add(
                              _buildMatchDetailRow(
                                Icons.person_off, 
                                'Perdente:', 
                                loserName, // Rimosso il punteggio
                                isWinner: false,
                                showIcon: true,
                              ),
                            );
                          }

                          matchContent = Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildMatchDetailRow(Icons.calendar_today, 'Data:', matchDate, showIcon: true),
                              _buildMatchDetailRow(Icons.category, 'Tipo:', 'Tutti contro tutti', showIcon: true),
                              // Nuova riga per il risultato completo
                              _buildMatchDetailRow(Icons.score, 'Risultato:', finalScore, showIcon: true),
                              _buildMatchDetailRow(
                                Icons.emoji_events, 
                                'Vincitore:', 
                                winnerName, // Rimosso il punteggio
                                isWinner: true,
                                showIcon: true,
                              ),
                              if (loserWidgets.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                const Text(
                                  'Sfidanti:',
                                  style: TextStyle(color: AppColors.white, fontSize: 15, fontWeight: FontWeight.bold),
                                ),
                                ...loserWidgets,
                              ],
                              _buildMatchDetailRow(Icons.trending_up, 'Variazione Elo:', '$eloDelta', showIcon: true),
                            ],
                          );
                        } else {
                          // Modalità Squadre (Team)
                          final List<dynamic> team1PlayerIds = match['team1'] ?? [];
                          final List<dynamic> team2PlayerIds = match['team2'] ?? [];

                          final String team1PlayersNames = _getPlayersNames(team1PlayerIds);
                          final String team2PlayersNames = _getPlayersNames(team2PlayerIds);

                          bool isTeam1Winner = winnerIdentifier == 'Team1';
                          bool isTeam2Winner = winnerIdentifier == 'Team2';

                          matchContent = Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildMatchDetailRow(Icons.calendar_today, 'Data:', matchDate, showIcon: true),
                              _buildMatchDetailRow(Icons.category, 'Tipo:', 'Doppio (2 vs 2)', showIcon: true),
                              // Nuova riga per il risultato completo
                              _buildMatchDetailRow(Icons.score, 'Risultato:', finalScore, showIcon: true),
                              _buildMatchDetailRow(
                                Icons.group, 
                                'Team 1:', 
                                team1PlayersNames, // Rimosso il punteggio
                                isWinner: isTeam1Winner,
                                showIcon: true,
                              ),
                              _buildMatchDetailRow(
                                Icons.group, 
                                'Team 2:', 
                                team2PlayersNames, // Rimosso il punteggio
                                isWinner: isTeam2Winner,
                                showIcon: true,
                              ),
                              _buildMatchDetailRow(Icons.trending_up, 'Variazione Elo:', '$eloDelta', showIcon: true),
                            ],
                          );
                        }

                        return Card(
                          color: AppColors.darkBlueVariant,
                          margin: const EdgeInsets.symmetric(vertical: 10.0),
                          elevation: 8,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15.0)),
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: matchContent, // Contenuto dinamico
                          ),
                        );
                      },
                    );
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Helper per costruire una riga di dettaglio della partita
  // Aggiunto un parametro opzionale isWinner per la colorazione e showIcon per controllare la visibilità dell'icona
  Widget _buildMatchDetailRow(IconData? icon, String label, String value, {bool isWinner = false, bool showIcon = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showIcon && icon != null) ...[ // Mostra l'icona solo se showIcon è true e icon non è nullo
            Icon(icon, color: AppColors.white.withOpacity(0.7), size: 18),
            const SizedBox(width: 8),
          ],
          Text(
            label,
            style: TextStyle(color: AppColors.white.withOpacity(0.8), fontSize: 15, fontWeight: FontWeight.bold),
          ),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              value,
              // Usa AppColors.azure se isWinner è true, altrimenti AppColors.white
              style: TextStyle(color: isWinner ? AppColors.azure : AppColors.white, fontSize: 15),
              overflow: TextOverflow.ellipsis, // Gestisce il testo lungo
              maxLines: 2,
            ),
          ),
        ],
      ),
    );
  }
}
