// lib/widgets/pending_bets_list.dart
import 'package:flutter/material.dart';
import '../config/app_theme.dart';
import '../services/player_service.dart';

class PendingBetsList extends StatelessWidget {
  final String playerId;
  final PlayerService playerService;
  final List<Map<String, dynamic>> allPlayers;
  final String Function(String) getSportDisplayString;
  final String Function(List<Map<String, dynamic>>) getPlayersDisplayName;

  const PendingBetsList({
    super.key,
    required this.playerId,
    required this.playerService,
    required this.allPlayers,
    required this.getSportDisplayString,
    required this.getPlayersDisplayName,
  });

  // Helper per ottenere l'icona dello sport
  IconData _getSportIcon(String sportName) {
    switch (sportName) {
      case 'tennis':
        return Icons.sports_tennis;
      case 'ping-pong':
        return Icons.sports_golf;
      case 'calcetto':
        return Icons.sports_soccer;
      default:
        return Icons.attach_money;
    }
  }

  // Helper per ottenere il colore del bordo in base allo stato della scommessa
  Color _getBetBorderColor(String status) {
    switch (status) {
      case 'won':
        return AppColors.green; // Verde per scommessa vinta
      case 'lost':
        return AppColors.black; // Rosso per scommessa persa
      case 'pending':
      default:
        return AppColors.azure; // Azzurro per scommessa in attesa (o default)
    }
  }

  // Helper per ottenere il colore del testo dello stato
  Color _getStatusTextColor(String status) {
    switch (status) {
      case 'won':
        return AppColors.green;
      case 'lost':
        return AppColors.red;
      case 'pending':
      default:
        return AppColors.gold; // O un altro colore per pending
    }
  }

  // Helper per ottenere il testo dello stato formattato
  String _getFormattedStatus(String status) {
    switch (status) {
      case 'won':
        return 'Vinta';
      case 'lost':
        return 'Persa';
      case 'pending':
        return 'In Attesa';
      default:
        return status;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StreamBuilder<List<Map<String, dynamic>>>(
          stream: playerService.getPlayerBetsStream(playerId),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(color: AppColors.azure),
              );
            }
            if (snapshot.hasError) {
              return Center(
                child: Text(
                  'Errore nel caricamento delle scommesse: ${snapshot.error}',
                  style: const TextStyle(color: AppColors.red),
                ),
              );
            }
            if (!snapshot.hasData || snapshot.data!.isEmpty) {
              return const Center(
                child: Text(
                  'Nessuna scommessa trovata.',
                  style: TextStyle(color: AppColors.lightBlue),
                ),
              );
            }

            final allBets = snapshot.data!;

            // Filtra e ordina le scommesse
            final List<Map<String, dynamic>> pendingBets = allBets
                .where((bet) => bet['status'] == 'pending')
                .toList()
                ..sort((a, b) => b['date'].compareTo(a['date'])); // Ordina le pending dalla più recente

            final List<Map<String, dynamic>> finishedBets = allBets
                .where((bet) => bet['status'] == 'won' || bet['status'] == 'lost')
                .toList()
                ..sort((a, b) => b['date'].compareTo(a['date'])); // Ordina le finite dalla più recente

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Sezione Scommesse in Attesa
                if (pendingBets.isNotEmpty) ...[
                  const Text(
                    'Scommesse in Attesa:',
                    style: TextStyle(
                      color: AppColors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: pendingBets.length,
                    itemBuilder: (context, index) {
                      final bet = pendingBets[index];
                      final String betStatus = bet['status'];

                      final List<String> team1PlayerIds = List<String>.from(bet['team1']);
                      final List<String> team2PlayerIds = List<String>.from(bet['team2']);

                      final List<Map<String, dynamic>> team1Players = allPlayers
                          .where((p) => team1PlayerIds.contains(p['id']))
                          .toList();
                      final List<Map<String, dynamic>> team2Players = allPlayers
                          .where((p) => team2PlayerIds.contains(p['id']))
                          .toList();

                      List<Map<String, dynamic>> winningTeamActualPlayers;
                      List<Map<String, dynamic>> challengerTeamActualPlayers;

                      if (bet['predictedWinner'] == 'team1') {
                        winningTeamActualPlayers = team1Players;
                        challengerTeamActualPlayers = team2Players;
                      } else {
                        winningTeamActualPlayers = team2Players;
                        challengerTeamActualPlayers = team1Players;
                      }

                      String winningTeamPlayersDisplay = getPlayersDisplayName(winningTeamActualPlayers);
                      String challengerTeamPlayersDisplay = getPlayersDisplayName(challengerTeamActualPlayers);

                      final double potentialWin = (bet['betAmount'] as int) * (bet['odds'] as double);

                      return Card(
                        color: AppColors.darkBlueVariant,
                        margin: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 4.0),
                        elevation: 8,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15.0),
                          side: BorderSide(color: _getBetBorderColor(betStatus), width: 2.0),
                        ),
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(15.0),
                            gradient: const LinearGradient(
                              colors: [AppColors.darkBlueVariant, AppColors.black],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      Icon(_getSportIcon(bet['sport']), color: AppColors.gold, size: 20),
                                      const SizedBox(width: 8),
                                      Text(
                                        'Sport: ${getSportDisplayString(bet['sport'])}',
                                        style: const TextStyle(color: AppColors.white, fontWeight: FontWeight.bold, fontSize: 16),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    'Data: ${bet['date']}',
                                    style: const TextStyle(color: AppColors.lightBlue, fontSize: 13),
                                  ),
                                ],
                              ),
                              const Divider(color: AppColors.lightBlue, height: 20, thickness: 0.5),
                              Text(
                                'La tua previsione: $winningTeamPlayersDisplay',
                                style: const TextStyle(color: AppColors.white, fontSize: 14),
                              ),
                              Text(
                                'Squadra Sfidante: $challengerTeamPlayersDisplay',
                                style: const TextStyle(color: AppColors.white, fontSize: 14),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Importo:',
                                        style: TextStyle(color: AppColors.white, fontSize: 14),
                                      ),
                                      Text(
                                        '${bet['betAmount']} £',
                                        style: const TextStyle(color: AppColors.azure, fontWeight: FontWeight.bold, fontSize: 16),
                                      ),
                                    ],
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      const Text(
                                        'Quota:',
                                        style: TextStyle(color: AppColors.white, fontSize: 14),
                                      ),
                                      Text(
                                        bet['odds'].toStringAsFixed(2),
                                        style: const TextStyle(color: AppColors.azure, fontWeight: FontWeight.bold, fontSize: 16),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Align(
                                alignment: Alignment.centerRight,
                                child: Text(
                                  // Modifica qui: "Vincita" o "Vincita Potenziale"
                                  betStatus == 'won' ? 'Vincita: ${potentialWin.floor()} £' : 'Vincita Potenziale: ${potentialWin.floor()} £',
                                  style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.bold, fontSize: 18),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],

                // Sezione Storico Scommesse (più compatta)
                if (finishedBets.isNotEmpty) ...[
                  const SizedBox(height: 30), // Spazio tra le sezioni
                  const Text(
                    'Storico Scommesse:',
                    style: TextStyle(
                      color: AppColors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: finishedBets.length,
                    itemBuilder: (context, index) {
                      final bet = finishedBets[index];
                      final String betStatus = bet['status'];

                      final List<String> team1PlayerIds = List<String>.from(bet['team1']);
                      final List<String> team2PlayerIds = List<String>.from(bet['team2']);

                      final List<Map<String, dynamic>> team1Players = allPlayers
                          .where((p) => team1PlayerIds.contains(p['id']))
                          .toList();
                      final List<Map<String, dynamic>> team2Players = allPlayers
                          .where((p) => team2PlayerIds.contains(p['id']))
                          .toList();

                      List<Map<String, dynamic>> winningTeamActualPlayers;
                      List<Map<String, dynamic>> challengerTeamActualPlayers;

                      if (bet['predictedWinner'] == 'team1') {
                        winningTeamActualPlayers = team1Players;
                        challengerTeamActualPlayers = team2Players;
                      } else {
                        winningTeamActualPlayers = team2Players;
                        challengerTeamActualPlayers = team1Players;
                      }

                      String winningTeamPlayersDisplay = getPlayersDisplayName(winningTeamActualPlayers);
                      String challengerTeamPlayersDisplay = getPlayersDisplayName(challengerTeamActualPlayers);
                      final double potentialWin = (bet['betAmount'] as int) * (bet['odds'] as double);

                      return Card(
                        color: AppColors.darkBlueVariant.withOpacity(0.7), // Colore leggermente più scuro
                        margin: const EdgeInsets.symmetric(vertical: 4.0, horizontal: 2.0), // Margini ridotti
                        elevation: 4, // Elevazione ridotta
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10.0), // Bordi leggermente meno arrotondati
                          side: BorderSide(color: _getBetBorderColor(betStatus), width: 1.0), // Bordo più sottile
                        ),
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10.0),
                            gradient: LinearGradient( // Sfumatura più tenue
                              colors: [AppColors.darkBlueVariant.withOpacity(0.5), AppColors.black.withOpacity(0.5)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          padding: const EdgeInsets.all(10.0), // Padding ridotto
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      Icon(_getSportIcon(bet['sport']), color: AppColors.gold.withOpacity(0.7), size: 16), // Icona più piccola
                                      const SizedBox(width: 6),
                                      Text(
                                        '${getSportDisplayString(bet['sport'])} - ${bet['date']}', // Sport e data sulla stessa riga
                                        style: const TextStyle(color: AppColors.white, fontWeight: FontWeight.bold, fontSize: 14), // Font più piccolo
                                      ),
                                    ],
                                  ),
                                  Text(
                                    _getFormattedStatus(betStatus),
                                    style: TextStyle(
                                      color: _getStatusTextColor(betStatus),
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14, // Font più piccolo
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 5),
                              Text(
                                'Previsione: $winningTeamPlayersDisplay',
                                style: const TextStyle(color: AppColors.lightBlue, fontSize: 12), // Font più piccolo
                              ),
                              Text( // Aggiunto il testo per la squadra sfidante
                                'Sfidante: $challengerTeamPlayersDisplay',
                                style: const TextStyle(color: AppColors.white, fontSize: 12), // Font più piccolo
                              ),
                              Align(
                                alignment: Alignment.centerRight,
                                child: Text(
                                  // Modifica qui: "Vincita" o "Vincita Potenziale"
                                  betStatus == 'won' ? 'Vincita: ${potentialWin.floor()} £' : 'Vincita Potenziale: ${potentialWin.floor()} £',
                                  style: const TextStyle(color: AppColors.gold, fontSize: 14), // Font più piccolo
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
                if (pendingBets.isEmpty && finishedBets.isEmpty)
                  const Center(
                    child: Text(
                      'Nessuna scommessa trovata.',
                      style: TextStyle(color: AppColors.lightBlue),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
