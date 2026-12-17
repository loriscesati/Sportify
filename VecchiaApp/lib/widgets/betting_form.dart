import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // Import per TextInputFormatter
import '../config/app_theme.dart';
import '../utils/enum.dart'; // Importa l'enum Team e le funzioni helper

/// Widget che incapsula la sezione di scommessa:
/// - Display delle squadre formate
/// - Selezione del team vincente con quote
/// - Input dell'importo della scommessa
/// - Pulsante per piazzare la scommessa
class BettingForm extends StatelessWidget {
  final List<Map<String, dynamic>> selectedTeamPlayers;
  final double team1Odds;
  final double team2Odds;
  final Team? selectedWinningTeam;
  final ValueChanged<Team?> onWinningTeamSelected;
  final TextEditingController betAmountController;
  final FormFieldValidator<String>? betAmountValidator;
  final VoidCallback onPlaceBet;
  final bool isLoading;

  const BettingForm({
    super.key,
    required this.selectedTeamPlayers,
    required this.team1Odds,
    required this.team2Odds,
    required this.selectedWinningTeam,
    required this.onWinningTeamSelected,
    required this.betAmountController,
    required this.betAmountValidator,
    required this.onPlaceBet,
    required this.isLoading,
  });

  // Helper per ottenere il nome visualizzato dei giocatori di un team
  String _getPlayersDisplayName(List<Map<String, dynamic>> players) {
    if (players.isEmpty) return '';
    if (players.length == 1) {
      return '${players[0]['nome']} ${players[0]['cognome']}';
    }
    return players.map((p) => '${p['nome']} ${p['cognome']}').join(' ');
  }

  Widget _buildTeamDisplay(String teamName, List<Map<String, dynamic>> teamPlayers) {
    if (teamPlayers.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$teamName:',
          style: const TextStyle(
            color: AppColors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: teamPlayers.map((player) {
            return Text(
              '  - ${player['nome']} ${player['cognome']}',
              style: const TextStyle(
                color: AppColors.lightBlue,
                fontSize: 14,
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    List<Map<String, dynamic>> team1 = [];
    List<Map<String, dynamic>> team2 = [];

    for (int i = 0; i < selectedTeamPlayers.length; i++) {
      if (i % 2 == 0) {
        team1.add(selectedTeamPlayers[i]);
      } else {
        team2.add(selectedTeamPlayers[i]);
      }
    }

    String team1DisplayName = _getPlayersDisplayName(team1);
    String team2DisplayName = _getPlayersDisplayName(team2);

    return Column(
      children: [
        Card(
          color: AppColors.darkBlueVariant,
          elevation: 5,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15.0),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Squadre Formate:',
                  style: TextStyle(
                    color: AppColors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                _buildTeamDisplay('Squadra 1', team1),
                const SizedBox(height: 10),
                _buildTeamDisplay('Squadra 2', team2),
                const SizedBox(height: 20),

                const Text(
                  'Quote di Scommessa:',
                  style: TextStyle(
                    color: AppColors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: Column(
                          children: [
                            Text(
                              team1DisplayName,
                              style: TextStyle(
                                color: selectedWinningTeam == Team.team1 ? AppColors.black : AppColors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            Text(
                              'Quota: ${team1Odds.toStringAsFixed(2)}',
                              style: TextStyle(
                                color: selectedWinningTeam == Team.team1 ? AppColors.black : AppColors.lightBlue,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                        selected: selectedWinningTeam == Team.team1,
                        onSelected: (selected) => onWinningTeamSelected(selected ? Team.team1 : null),
                        selectedColor: AppColors.azure.withOpacity(0.7),
                        backgroundColor: AppColors.black.withOpacity(0.7),
                        padding: const EdgeInsets.symmetric(
                          vertical: 10,
                          horizontal: 15,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10.0),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ChoiceChip(
                        label: Column(
                          children: [
                            Text(
                              team2DisplayName,
                              style: TextStyle(
                                color: selectedWinningTeam == Team.team2 ? AppColors.black : AppColors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            Text(
                              'Quota: ${team2Odds.toStringAsFixed(2)}',
                              style: TextStyle(
                                color: selectedWinningTeam == Team.team2 ? AppColors.black : AppColors.lightBlue,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                        selected: selectedWinningTeam == Team.team2,
                        onSelected: (selected) => onWinningTeamSelected(selected ? Team.team2 : null),
                        selectedColor: AppColors.azure.withOpacity(0.7),
                        backgroundColor: AppColors.black.withOpacity(0.7),
                        padding: const EdgeInsets.symmetric(
                          vertical: 10,
                          horizontal: 15,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10.0),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                TextFormField(
                  controller: betAmountController,
                  keyboardType: TextInputType.number,
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  decoration: InputDecoration(
                    labelText: 'Importo Scommessa (Lire)',
                    labelStyle: const TextStyle(color: AppColors.lightBlue),
                    enabledBorder: OutlineInputBorder(
                      borderSide: const BorderSide(color: AppColors.lightBlue),
                      borderRadius: BorderRadius.circular(10.0),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderSide: const BorderSide(color: AppColors.azure),
                      borderRadius: BorderRadius.circular(10.0),
                    ),
                    filled: true,
                    fillColor: AppColors.black.withOpacity(0.7),
                    prefixIcon: const Icon(Icons.money, color: AppColors.azure),
                  ),
                  style: const TextStyle(color: AppColors.lightBlue),
                  validator: betAmountValidator,
                ),
                const SizedBox(height: 20),
                Center(
                  child: ElevatedButton(
                    onPressed: isLoading ? null : onPlaceBet,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.azure,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 40,
                        vertical: 15,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30.0),
                      ),
                    ),
                    child: isLoading
                        ? const CircularProgressIndicator(color: AppColors.black)
                        : const Text(
                            'Piazza Scommessa',
                            style: TextStyle(fontSize: 18, color: AppColors.black),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
