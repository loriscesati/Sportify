// lib/widgets/sport_selection_dropdown.dart
import 'package:flutter/material.dart';
import '../config/app_theme.dart';
import '../pages/Betting/betting_page.dart'; // Importa l'enum Sport

class SportSelectionDropdown extends StatelessWidget {
  final Sport? selectedSport;
  final List<Sport> availableSports;
  final String Function(Sport) getSportDisplayName;
  final ValueChanged<Sport?> onChanged;

  const SportSelectionDropdown({
    super.key,
    required this.selectedSport,
    required this.availableSports,
    required this.getSportDisplayName,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<Sport>(
      value: selectedSport,
      decoration: InputDecoration(
        labelText: 'Seleziona Sport',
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
        prefixIcon: const Icon(Icons.sports_soccer, color: AppColors.azure),
      ),
      dropdownColor: AppColors.black,
      style: const TextStyle(color: AppColors.lightBlue),
      items: availableSports.map((Sport sport) {
        return DropdownMenuItem<Sport>(value: sport, child: Text(getSportDisplayName(sport)));
      }).toList(),
      onChanged: onChanged,
      validator: (value) {
        if (value == null) {
          return 'Seleziona uno sport';
        }
        return null;
      },
    );
  }
}
