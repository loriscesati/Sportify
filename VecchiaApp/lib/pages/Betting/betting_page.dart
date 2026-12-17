// betting_page.dart
// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables

import 'package:flutter/material.dart';
import 'dart:math' as math; // Per l'estensione DoubleRounding
import 'package:cloud_firestore/cloud_firestore.dart'; // Per accedere a FirebaseFirestore

import '../../config/app_theme.dart';
import '../../services/player_service.dart';
import '../../utils/betting_odds.dart'; // Importa il BettingOddsGenerator

// Importa i nuovi widget modulari
import '../../widgets/player_lire_display.dart';
import '../../widgets/sport_selection_dropdown.dart';
import '../../widgets/number_of_players_dropdown.dart';
import '../../widgets/player_selection_chip.dart';
import '../../widgets/betting_form_section.dart';
import '../../widgets/pending_bets_list.dart';

// Estensione per arrotondare i double a una specifica precisione
extension DoubleRounding on double {
  double roundToDoublePrec(int fractions) {
    num fac = math.pow(10, fractions);
    return (this * fac).round() / fac;
  }
}

// Enum per i tipi di sport disponibili
enum Sport {
  tennis,
  pingpong,
  calcetto,
}

// Enum per i team vincenti
enum Team {
  team1,
  team2,
}

class BettingPage extends StatefulWidget {
  final Map<String, dynamic> loggedInPlayer;

  const BettingPage({super.key, required this.loggedInPlayer});

  @override
  State<BettingPage> createState() => _BettingPageState();
}

class _BettingPageState extends State<BettingPage> {
  final PlayerService _playerService = PlayerService();
  Sport? _selectedSport;
  final List<Sport> _availableSports = Sport.values;
  int _numberOfPlayers = 0;
  final List<int> _tennisPlayerOptions = [2, 4];
  final List<int> _calcettoPlayerOptions = [10, 12, 14];

  List<Map<String, dynamic>> _allPlayers = [];
  List<Map<String, dynamic>> _selectedTeamPlayers = [];

  Map<String, dynamic>? _loggedInPlayerDetails;

  Team? _selectedWinningTeam;
  final TextEditingController _betAmountController = TextEditingController();
  double _team1Odds = 0.0;
  double _team2Odds = 0.0;
  bool _isLoading = false;
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _fetchPlayers();
    _listenToLoggedInPlayerDetails();
  }

  @override
  void dispose() {
    _betAmountController.dispose();
    super.dispose();
  }

  void _listenToLoggedInPlayerDetails() {
    _playerService.getPlayerStream(widget.loggedInPlayer['id']).listen((playerData) {
      if (mounted) {
        setState(() {
          _loggedInPlayerDetails = playerData;
        });
      }
    });
  }

  void _fetchPlayers() {
    _playerService.getAllPlayersStream().listen((players) {
      if (mounted) {
        setState(() {
          _allPlayers = players.where((player) => player['id'] != widget.loggedInPlayer['id']).toList();
        });
      }
    }, onError: (e) {
      if (mounted) {
        _showSnackBar('Errore nel caricamento dei giocatori: $e');
      }
    });
  }

  // Helper per ottenere il nome visualizzato dello sport dall'enum
  String _getSportDisplayName(Sport sport) {
    switch (sport) {
      case Sport.tennis:
        return 'Tennis';
      case Sport.pingpong:
        return 'Ping-pong';
      case Sport.calcetto:
        return 'Calcetto';
    }
  }

  // Helper per ottenere il nome dello sport come chiave per Firestore
  String _getSportFirestoreKey(Sport sport) {
    switch (sport) {
      case Sport.tennis:
        return 'tennis';
      case Sport.pingpong:
        return 'ping-pong';
      case Sport.calcetto:
        return 'calcetto';
    }
  }

  // Helper per ottenere il nome visualizzato dello sport da una stringa (es. da Firestore)
  String _getSportDisplayString(String firestoreSportName) {
    switch (firestoreSportName) {
      case 'tennis':
        return 'Tennis';
      case 'ping-pong':
        return 'Ping-pong';
      case 'calcetto':
        return 'Calcetto';
      default:
        return firestoreSportName;
    }
  }

  // Metodo per calcolare le quote in base ai giocatori selezionati
  void _generateOdds() async { // Reso async
    if (_selectedTeamPlayers.length != _numberOfPlayers || _numberOfPlayers == 0) {
      setState(() {
        _team1Odds = 0.0;
        _team2Odds = 0.0;
      });
      return;
    }

    List<Map<String, dynamic>> team1 = [];
    List<Map<String, dynamic>> team2 = [];

    // Popola i team in base all'ordine di selezione
    for (int i = 0; i < _selectedTeamPlayers.length; i++) {
      if (i % 2 == 0) {
        team1.add(_selectedTeamPlayers[i]);
      } else {
        team2.add(_selectedTeamPlayers[i]);
      }
    }

    String sportKey = _getSportFirestoreKey(_selectedSport!);

    setState(() { _isLoading = true; }); // Mostra l'indicatore di caricamento

    try {
      if (_numberOfPlayers == 2) { // È una partita 1v1
        // Delega il calcolo delle quote a BettingOddsGenerator
        final Map<String, double> odds = await BettingOddsGenerator.generateOdds(
          team1[0], // Assumendo che team1 abbia 1 giocatore
          team2[0], // Assumendo che team2 abbia 1 giocatore
          sportKey,
        );
        setState(() {
          _team1Odds = odds['Player1'] ?? 0.0;
          _team2Odds = odds['Player2'] ?? 0.0;
        });
      } else { // È una partita a squadre (4, 10, 12, 14 giocatori)
        // Calcolo delle quote semplificato per le partite a squadre
        // BettingOddsGenerator è progettato per storico 1v1, quindi non usiamo i suoi fattori storici qui.
        double team1Skill = 0;
        double team2Skill = 0;

        for (var player in team1) {
          team1Skill += (player['sport_details']?[sportKey]?['punteggio'] ?? 500).toDouble();
        }
        for (var player in team2) {
          team2Skill += (player['sport_details']?[sportKey]?['punteggio'] ?? 500).toDouble();
        }

        team1Skill = team1.isNotEmpty ? team1Skill / team1.length : 500;
        team2Skill = team2.isNotEmpty ? team2Skill / team2.length : 500;

        // Assicurati che le skill siano positive per evitare divisioni per zero
        team1Skill = math.max(1.0, team1Skill);
        team2Skill = math.max(1.0, team2Skill);

        double totalSkill = team1Skill + team2Skill;
        double probTeam1 = team1Skill / totalSkill;
        double probTeam2 = team2Skill / totalSkill;

        // Recupera houseEdgePercentage da Firebase per coerenza
        double houseEdge = 0.05; // Valore di default in caso di errore
        try {
          final doc = await FirebaseFirestore.instance.collection('banco').doc('stats').get();
          if (doc.exists && doc.data() != null) {
            houseEdge = (doc.data()!['houseEdgePercentage'] as num?)?.toDouble() ?? 0.05;
          }
        } catch (e) {
          debugPrint('Errore nel recupero di houseEdgePercentage per quote a squadre: $e');
        }

        double rawOddsTeam1 = 1 / probTeam1;
        double rawOddsTeam2 = 1 / probTeam2;

        double finalOddsTeam1 = rawOddsTeam1 * (1.0 - houseEdge);
        double finalOddsTeam2 = rawOddsTeam2 * (1.0 - houseEdge);

        // Applica i limiti min/max come nel calcolo originale
        finalOddsTeam1 = math.max(1.10, math.min(5.00, finalOddsTeam1));
        finalOddsTeam2 = math.max(1.10, math.min(5.00, finalOddsTeam2));

        setState(() {
          _team1Odds = finalOddsTeam1.roundToDoublePrec(2);
          _team2Odds = finalOddsTeam2.roundToDoublePrec(2);
        });
        debugPrint('Generated Team Odds: Team1: $_team1Odds, Team2: $_team2Odds (House Edge: ${houseEdge.toStringAsFixed(2)})');
      }
    } catch (e) {
      debugPrint('Errore generale nel calcolo delle quote: $e');
      _showSnackBar('Errore nel calcolo delle quote. Riprova.');
      setState(() {
        _team1Odds = 0.0;
        _team2Odds = 0.0;
      });
    } finally {
      setState(() { _isLoading = false; }); // Nasconde l'indicatore di caricamento
    }
  }

  // Helper per ottenere il nome visualizzato dei giocatori di un team
  String _getPlayersDisplayName(List<Map<String, dynamic>> players) {
    if (players.isEmpty) return '';
    if (players.length == 1) {
      return '${players[0]['nome']} ${players[0]['cognome']}';
    }
    return players.map((p) => '${p['nome']} ${p['cognome']}').join(' ');
  }

  // Metodo per piazzare la scommessa
  void _placeBet() async {
    if (!_formKey.currentState!.validate()) {
      _showSnackBar('Per favore, compila tutti i campi richiesti.');
      return;
    }

    if (_selectedSport == null) {
      _showSnackBar('Seleziona uno sport.');
      return;
    }
    if (_numberOfPlayers == 0) {
      _showSnackBar('Seleziona il numero di giocatori.');
      return;
    }
    if (_selectedTeamPlayers.length != _numberOfPlayers) {
      _showSnackBar('Seleziona il numero corretto di giocatori per formare le squadre.');
      return;
    }
    if (_selectedWinningTeam == null) {
      _showSnackBar('Seleziona il team vincente.');
      return;
    }

    final int betAmount = int.tryParse(_betAmountController.text) ?? 0;
    final int currentLire = _loggedInPlayerDetails?['lire'] ?? 0;

    if (betAmount <= 0) {
      _showSnackBar('L\'importo della scommessa deve essere maggiore di zero.');
      return;
    }
    if (betAmount > currentLire) {
      _showSnackBar('Fondi insufficienti. Hai $currentLire £ disponibili.');
      return;
    }

    List<Map<String, dynamic>> winningTeamPlayers = [];
    double finalOdds = 0.0;

    if (_selectedWinningTeam == Team.team1) {
      winningTeamPlayers = _selectedTeamPlayers.where((player) => _selectedTeamPlayers.indexOf(player) % 2 == 0).toList();
      finalOdds = _team1Odds;
    } else if (_selectedWinningTeam == Team.team2) {
      winningTeamPlayers = _selectedTeamPlayers.where((player) => _selectedTeamPlayers.indexOf(player) % 2 != 0).toList();
      finalOdds = _team2Odds;
    }

    // Se le quote sono 0.0, non permettere la scommessa
    if (finalOdds == 0.0) {
      _showSnackBar('Non è possibile piazzare scommesse per questa partita (quote non disponibili).');
      return;
    }

    String winningTeamDisplayName = _getPlayersDisplayName(winningTeamPlayers);
    final double potentialWin = betAmount * finalOdds;

    bool? confirm = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: AppColors.darkBlueVariant,
          title: const Text('Conferma Scommessa', style: TextStyle(color: AppColors.white)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Stai scommettendo $betAmount Lire sulla vincita di:',
                style: const TextStyle(color: AppColors.lightBlue, fontSize: 16),
              ),
              const SizedBox(height: 8),
              Text(
                winningTeamDisplayName,
                style: const TextStyle(color: AppColors.gold, fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              const Text(
                'Potenziale vincita:',
                style: TextStyle(color: AppColors.white, fontSize: 16),
              ),
              const SizedBox(height: 4),
              Text(
                '${potentialWin.floor()} £',
                style: const TextStyle(color: AppColors.gold, fontSize: 24, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Annulla', style: TextStyle(color: AppColors.red)),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Conferma', style: TextStyle(color: AppColors.azure)),
            ),
          ],
        );
      },
    );

    if (!confirm!) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      Map<String, dynamic> betData = {
        'playerId': widget.loggedInPlayer['id'],
        'sport': _getSportFirestoreKey(_selectedSport!), // Salva la chiave Firestore
        'team1': _selectedTeamPlayers
            .where((player) => _selectedTeamPlayers.indexOf(player) % 2 == 0)
            .map((p) => p['id'])
            .toList(),
        'team2': _selectedTeamPlayers
            .where((player) => _selectedTeamPlayers.indexOf(player) % 2 != 0)
            .map((p) => p['id'])
            .toList(),
        'predictedWinner': _selectedWinningTeam!.name, // Salva il nome dell'enum
        'betAmount': betAmount,
        'odds': finalOdds,
        'date': DateTime.now().toIso8601String().substring(0, 10),
        'status': 'pending',
      };

      await _playerService.addBet(betData);
      await _playerService.updatePlayerLire(
        widget.loggedInPlayer['id'],
        currentLire - betAmount,
      );

      _showSnackBar('Scommessa piazzata con successo!');
      _betAmountController.clear();
      setState(() {
        _selectedWinningTeam = null;
        _selectedTeamPlayers = [];
        _numberOfPlayers = 0;
        _selectedSport = null;
        _team1Odds = 0.0;
        _team2Odds = 0.0;
      });
    } catch (e) {
      _showSnackBar('Errore durante il piazzamento della scommessa: $e');
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final int currentLire = _loggedInPlayerDetails?['lire'] ?? widget.loggedInPlayer['lire'] ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Betting live - ${widget.loggedInPlayer['nome']} ',
          style: const TextStyle(color: AppColors.white),
        ),
        iconTheme: const IconThemeData(color: AppColors.white),
        backgroundColor: AppColors.darkBlue,
        toolbarHeight: 60,
      ),

      body: Container(
        decoration: const BoxDecoration(color: AppColors.darkGrey),
        padding: const EdgeInsets.all(16.0),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // Widget per visualizzare le lire del giocatore
                PlayerLireDisplay(lire: currentLire),
                const SizedBox(height: 20),

                // Widget per la selezione dello sport
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 350.0),
                    child: SportSelectionDropdown(
                      selectedSport: _selectedSport,
                      availableSports: _availableSports,
                      getSportDisplayName: _getSportDisplayName,
                      onChanged: (newValue) {
                        setState(() {
                          _selectedSport = newValue;
                          _numberOfPlayers = 0;
                          _selectedTeamPlayers = [];
                          _selectedWinningTeam = null;
                          _betAmountController.clear();
                          _team1Odds = 0.0;
                          _team2Odds = 0.0;
                        });
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Widget per la selezione del numero di giocatori
                if (_selectedSport != null)
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 350.0),
                      child: NumberOfPlayersDropdown(
                        selectedSport: _selectedSport!,
                        numberOfPlayers: _numberOfPlayers,
                        tennisPlayerOptions: _tennisPlayerOptions,
                        calcettoPlayerOptions: _calcettoPlayerOptions,
                        onChanged: (newValue) {
                          setState(() {
                            _numberOfPlayers = newValue!;
                            _selectedTeamPlayers = [];
                            _selectedWinningTeam = null;
                            _betAmountController.clear();
                            _team1Odds = 0.0;
                            _team2Odds = 0.0;
                          });
                        },
                      ),
                    ),
                  ),
                const SizedBox(height: 20),

                // Widget per la selezione dei giocatori
                if (_selectedSport != null && _numberOfPlayers > 0)
                  PlayerSelectionChips(
                    allPlayers: _allPlayers,
                    selectedTeamPlayers: _selectedTeamPlayers,
                    numberOfPlayers: _numberOfPlayers,
                    onPlayerSelected: (player, isSelected) {
                      setState(() {
                        if (isSelected) {
                          if (_selectedTeamPlayers.length < _numberOfPlayers) {
                            _selectedTeamPlayers.add(player);
                            if (_selectedTeamPlayers.length == _numberOfPlayers) {
                              _generateOdds(); // Genera le quote quando i giocatori sono tutti selezionati
                            }
                          } else {
                            _showSnackBar('Hai già selezionato $_numberOfPlayers giocatori.');
                          }
                        } else {
                          _selectedTeamPlayers.removeWhere((p) => p['id'] == player['id']);
                          _team1Odds = 0.0;
                          _team2Odds = 0.0;
                          _selectedWinningTeam = null;
                        }
                      });
                    },
                    showSnackBar: _showSnackBar,
                  ),
                const SizedBox(height: 20),

                // Widget per la sezione di scommessa
                if (_selectedTeamPlayers.length == _numberOfPlayers && _numberOfPlayers > 0)
                  BettingFormSection(
                    selectedTeamPlayers: _selectedTeamPlayers,
                    team1Odds: _team1Odds,
                    team2Odds: _team2Odds,
                    selectedWinningTeam: _selectedWinningTeam,
                    betAmountController: _betAmountController,
                    isLoading: _isLoading,
                    loggedInPlayerLire: currentLire,
                    onWinningTeamSelected: (team) {
                      setState(() {
                        _selectedWinningTeam = team;
                      });
                    },
                    onPlaceBet: _placeBet,
                    getPlayersDisplayName: _getPlayersDisplayName,
                  ),

                const SizedBox(height: 30),

                // Widget per visualizzare le scommesse in attesa
                PendingBetsList(
                  playerId: widget.loggedInPlayer['id'],
                  playerService: _playerService,
                  allPlayers: _allPlayers,
                  getSportDisplayString: _getSportDisplayString,
                  getPlayersDisplayName: _getPlayersDisplayName,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
