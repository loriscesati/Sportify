import 'package:flutter/material.dart';

enum ScoreType {
  simple, // Calcio (3 - 1): Vince chi ha di più
  sets,   // Tennis (6-4, 6-2)
  winnerTakesAll, // Carte, Bang, Trivia (Uno vince, altri perdono)
  countdown // Freccette: Vince chi arriva a 0 (ha di meno)
}

enum EloType {
  oneVsOne,   // 1v1 o Team vs Team
  freeForAll  // 1 vincitore, N perdenti
}

class SportConfig {
  final String name;
  final IconData icon;
  final ScoreType scoreType;
  final EloType eloType;

  const SportConfig({
    required this.name,
    required this.icon,
    required this.scoreType,
    required this.eloType,
  });

  static const Map<String, SportConfig> configurations = {
    // SPORT CLASSICI
    'Calcio': SportConfig(
      name: 'Calcio',
      icon: Icons.sports_soccer,
      scoreType: ScoreType.simple,
      eloType: EloType.oneVsOne,
    ),
    'Tennis': SportConfig(
      name: 'Tennis',
      icon: Icons.sports_tennis,
      scoreType: ScoreType.sets,
      eloType: EloType.oneVsOne,
    ),
    'Ping Pong': SportConfig(
      name: 'Ping Pong',
      icon: Icons.sports_golf_outlined,
      scoreType: ScoreType.simple,
      eloType: EloType.oneVsOne,
    ),

    // CARTE
    'Carte': SportConfig(
      name: 'Carte',
      icon: Icons.style,
      scoreType: ScoreType.winnerTakesAll,
      eloType: EloType.freeForAll,
    ),

    // GIOCHI IN SCATOLA
    'Freccette': SportConfig(
      name: 'Freccette',
      icon: Icons.gps_fixed,
      scoreType: ScoreType.countdown,
      eloType: EloType.oneVsOne,
    ),
    'Bang': SportConfig(
      name: 'Bang',
      icon: Icons.local_police, // Stella da sceriffo
      scoreType: ScoreType.winnerTakesAll, // Logica Elo come Carte
      eloType: EloType.freeForAll,
    ),
    'Trivia': SportConfig(
      name: 'Trivia',
      icon: Icons.psychology, // Cervello/Quiz
      scoreType: ScoreType.winnerTakesAll, // Logica Elo come Carte
      eloType: EloType.freeForAll,
    ),
  };

  static SportConfig get(String sportName) {
    return configurations[sportName] ?? configurations['Calcio']!;
  }
}