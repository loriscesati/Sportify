// lib/widgets/player_selection_chips.dart

import 'package:flutter/material.dart';
import '../config/app_theme.dart';

/// Widget per la selezione dei giocatori tramite FilterChip.
class PlayerSelectionChips extends StatelessWidget {
  final List<Map<String, dynamic>> allPlayers;
  final List<Map<String, dynamic>> selectedTeamPlayers;
  final int numberOfPlayers;
  final Function(Map<String, dynamic> player, bool selected) onPlayerSelected;
  final Function(String message) showSnackBar;

  const PlayerSelectionChips({
    super.key,
    required this.allPlayers,
    required this.selectedTeamPlayers,
    required this.numberOfPlayers,
    required this.onPlayerSelected,
    required this.showSnackBar,
  });

  @override
  Widget build(BuildContext context) {
    if (allPlayers.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.azure),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Seleziona $numberOfPlayers giocatori per le squadre:',
          style: const TextStyle(
            color: AppColors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8.0,
          runSpacing: 4.0,
          children: allPlayers.map((player) {
            final playerId = player['id'] as String;
            final playerName = '${player['nome']} ${player['cognome']}';
            final isSelected = selectedTeamPlayers.any((p) => p['id'] == playerId);

            return FilterChip(
              label: Text(playerName),
              selected: isSelected,
              onSelected: (selected) {
                if (selected && selectedTeamPlayers.length >= numberOfPlayers) {
                  showSnackBar('Hai già selezionato $numberOfPlayers giocatori.');
                  return;
                }
                onPlayerSelected(player, selected);
              },
              backgroundColor: AppColors.darkBlueVariant,
              selectedColor: AppColors.azure.withOpacity(0.7),
              labelStyle: TextStyle(
                color: isSelected ? AppColors.black : AppColors.white,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
              checkmarkColor: AppColors.black,
            );
          }).toList(),
        ),
        if (selectedTeamPlayers.length != numberOfPlayers)
          Padding(
            padding: const EdgeInsets.only(top: 8.0),
            child: Text(
              'Selezionati: ${selectedTeamPlayers.length}/$numberOfPlayers',
              style: const TextStyle(color: AppColors.red, fontSize: 14),
            ),
          ),
      ],
    );
  }
}
