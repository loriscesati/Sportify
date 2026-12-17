// lib/widgets/team_display_card.dart
import 'package:flutter/material.dart';
import '../config/app_theme.dart';

class TeamDisplayCard extends StatelessWidget {
  final String teamName;
  final List<Map<String, dynamic>> teamPlayers;

  const TeamDisplayCard({
    super.key,
    required this.teamName,
    required this.teamPlayers,
  });

  @override
  Widget build(BuildContext context) {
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
}
