// lib/widgets/player_lire_display.dart
import 'package:flutter/material.dart';
import '../config/app_theme.dart'; // Assicurati che il percorso sia corretto

class PlayerLireDisplay extends StatelessWidget {
  final int lire;

  const PlayerLireDisplay({super.key, required this.lire});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.darkBlueVariant,
      elevation: 5,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15.0)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Le tue Lire:',
              style: TextStyle(
                color: AppColors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              '$lire £',
              style: const TextStyle(
                color: AppColors.gold,
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
