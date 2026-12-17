// lib/widgets/number_of_players_dropdown.dart
import 'package:flutter/material.dart';
import '../config/app_theme.dart';
import '../pages/Betting/betting_page.dart'; // Importa l'enum Sport

class NumberOfPlayersDropdown extends StatelessWidget {
  final Sport selectedSport;
  final int numberOfPlayers;
  final List<int> tennisPlayerOptions;
  final List<int> calcettoPlayerOptions;
  final ValueChanged<int?> onChanged;

  const NumberOfPlayersDropdown({
    super.key,
    required this.selectedSport,
    required this.numberOfPlayers,
    required this.tennisPlayerOptions,
    required this.calcettoPlayerOptions,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    List<int> options = [];
    if (selectedSport == Sport.tennis) {
      options = tennisPlayerOptions;
    } else if (selectedSport == Sport.calcetto) {
      options = calcettoPlayerOptions;
    } else if (selectedSport == Sport.pingpong) {
      options = [2];
    }

    if (options.isEmpty) return const SizedBox.shrink();

    return DropdownButtonFormField<int>(
      value: numberOfPlayers == 0 ? null : numberOfPlayers,
      decoration: InputDecoration(
        labelText: 'Numero di Giocatori',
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
        prefixIcon: const Icon(Icons.group, color: AppColors.azure),
      ),
      dropdownColor: AppColors.black,
      style: const TextStyle(color: AppColors.lightBlue),
      items: options.map((int count) {
        return DropdownMenuItem<int>(
          value: count,
          child: Text('$count giocatori'),
        );
      }).toList(),
      onChanged: onChanged,
      validator: (value) {
        if (value == null || value == 0) {
          return 'Seleziona il numero di giocatori';
        }
        return null;
      },
    );
  }
}
