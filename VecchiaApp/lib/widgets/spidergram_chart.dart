// lib/widgets/spidergram_chart.dart

import 'package:flutter/material.dart';
import 'dart:math' as math;
import '../config/app_theme.dart';
import '../models/player_stats.dart'; // Importa il modello PlayerStats

/// Widget per disegnare il grafico a ragnatela delle statistiche del giocatore.
class SpidergramChart extends StatelessWidget {
  final PlayerStats stats;
  final double maxWinRate;
  final double maxAttackRating;
  final double maxDefenseRating;
  final double maxGamesPlayed;
  final double maxDecisiveWinRate; // Modificato da maxDecisiveness

  const SpidergramChart({
    super.key,
    required this.stats,
    required this.maxWinRate,
    required this.maxAttackRating,
    required this.maxDefenseRating,
    required this.maxGamesPlayed,
    required this.maxDecisiveWinRate, // Modificato
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _SpidergramPainter(
        stats: stats,
        maxWinRate: maxWinRate,
        maxAttackRating: maxAttackRating,
        maxDefenseRating: maxDefenseRating,
        maxGamesPlayed: maxGamesPlayed,
        maxDecisiveWinRate: maxDecisiveWinRate, // Modificato
      ),
    );
  }
}

/// Painter personalizzato per disegnare il grafico a ragnatela.
class _SpidergramPainter extends CustomPainter {
  final PlayerStats stats;
  final double maxWinRate;
  final double maxAttackRating;
  final double maxDefenseRating;
  final double maxGamesPlayed;
  final double maxDecisiveWinRate; // Modificato da maxDecisiveness

  // Nuovo valore per il raggio minimo di plot (40% del raggio totale)
  // Aumentato per rendere il poligono più visibile anche con valori bassi.
  final double _minPlotRatio = 0.40; 

  _SpidergramPainter({
    required this.stats,
    required this.maxWinRate,
    required this.maxDefenseRating,
    required this.maxAttackRating,
    required this.maxGamesPlayed,
    required this.maxDecisiveWinRate, // Modificato
  });

  // Funzione helper per applicare il raggio minimo di plot
  double _applyMinPlotRatio(double normalizedValue) {
    // Se il valore normalizzato è 0, lo imposta al _minPlotRatio.
    // Altrimenti, scala il valore tra _minPlotRatio e 1.0.
    return normalizedValue * (1 - _minPlotRatio) + _minPlotRatio;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final double centerX = size.width / 2;
    final double centerY = size.height / 2;
    final double radius = math.min(centerX, centerY) * 0.8;

    final Paint axisPaint = Paint()
      ..color = AppColors.lightBlue.withOpacity(0.5)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    final Paint gridPaint = Paint()
      ..color = AppColors.lightBlue.withOpacity(0.2)
      ..strokeWidth = 0.5
      ..style = PaintingStyle.stroke;

    final Paint fillPaint = Paint()
      ..color = AppColors.azure.withOpacity(0.4)
      ..style = PaintingStyle.fill;

    final Paint borderPaint = Paint()
      ..color = AppColors.azure
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    const int numAxes = 5;
    final double angleIncrement = (2 * math.pi) / numAxes;

    // Disegna la griglia (cerchi concentrici)
    for (int i = 1; i <= 3; i++) {
      canvas.drawCircle(Offset(centerX, centerY), radius / 3 * i, gridPaint);
    }

    // Definisci le etichette e le icone per ogni asse
    final List<Map<String, dynamic>> axisInfo = const [
      {'label': 'Dominanza', 'icon': Icons.military_tech, 'color': AppColors.gold},
      {'label': 'Attacco', 'icon': Icons.sports_baseball, 'color': AppColors.lightBlue},
      {'label': 'Difesa', 'icon': Icons.shield, 'color': AppColors.lightBlue},
      {'label': 'Dedizione', 'icon': Icons.fitness_center, 'color': AppColors.azure},
      {'label': 'Decisività', 'icon': Icons.star, 'color': AppColors.gold},
    ];

    // Disegna gli assi, le etichette e le icone
    for (int i = 0; i < numAxes; i++) {
      final double angle = i * angleIncrement - math.pi / 2; // Inizia dall'alto
      final Offset axisEndPoint = Offset(
        centerX + radius * math.cos(angle),
        centerY + radius * math.sin(angle),
      );
      canvas.drawLine(Offset(centerX, centerY), axisEndPoint, axisPaint);

      // Disegna etichetta asse
      final TextPainter labelPainter = TextPainter(
        text: TextSpan(
          text: axisInfo[i]['label'],
          style: TextStyle(
            color: AppColors.white.withOpacity(0.9),
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      // Posiziona l'etichetta leggermente fuori dal raggio
      final double labelOffset = 25; // Aumentato l'offset per le etichette
      final Offset labelPosition = Offset(
        centerX + (radius + labelOffset) * math.cos(angle) - labelPainter.width / 2,
        centerY + (radius + labelOffset) * math.sin(angle) - labelPainter.height / 2,
      );
      labelPainter.paint(canvas, labelPosition);

      // Disegna l'icona ancora più all'esterno rispetto all'etichetta
      final TextPainter iconPainter = TextPainter(
        text: TextSpan(
          text: String.fromCharCode(axisInfo[i]['icon'].codePoint),
          style: TextStyle(
            fontFamily: axisInfo[i]['icon'].fontFamily,
            fontSize: 16, // Dimensione dell'icona
            color: axisInfo[i]['color'], // Colore dell'icona
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final double iconOffsetFromLabel = 10; // Spazio tra etichetta e icona
      final Offset iconPosition = Offset(
        centerX + (radius + labelOffset + iconOffsetFromLabel) * math.cos(angle) - iconPainter.width / 2,
        centerY + (radius + labelOffset + iconOffsetFromLabel) * math.sin(angle) - iconPainter.height / 2,
      );
      iconPainter.paint(canvas, iconPosition);
    }

    // Calcola i punti del poligono delle statistiche
    final List<Offset> points = [];

    // Dominanza (Win Rate)
    final double normalizedWinRate = _applyMinPlotRatio(stats.winRate / maxWinRate);
    points.add(Offset(
      centerX + radius * normalizedWinRate * math.cos(0 * angleIncrement - math.pi / 2),
      centerY + radius * normalizedWinRate * math.sin(0 * angleIncrement - math.pi / 2),
    ));

    // Attacco (Punti Fatti/Partita)
    final double normalizedAttack = _applyMinPlotRatio(stats.attackRating / (maxAttackRating == 0 ? 1 : maxAttackRating));
    points.add(Offset(
      centerX + radius * normalizedAttack * math.cos(1 * angleIncrement - math.pi / 2),
      centerY + radius * normalizedAttack * math.sin(1 * angleIncrement - math.pi / 2),
    ));

    // Difesa (Punti Subiti/Partita) - Invertito per mostrare "migliore difesa" come valore più alto
    final double rawNormalizedDefense = 1.0 - (stats.defenseRating / (maxDefenseRating == 0 ? 1 : maxDefenseRating));
    final double normalizedDefense = _applyMinPlotRatio(rawNormalizedDefense);
    points.add(Offset(
      centerX + radius * normalizedDefense * math.cos(2 * angleIncrement - math.pi / 2),
      centerY + radius * normalizedDefense * math.sin(2 * angleIncrement - math.pi / 2),
    ));

    // Dedizione (Partite Giocate)
    final double normalizedGamesPlayed = _applyMinPlotRatio(stats.gamesPlayed / (maxGamesPlayed == 0 ? 1 : maxGamesPlayed));
    points.add(Offset(
      centerX + radius * normalizedGamesPlayed * math.cos(3 * angleIncrement - math.pi / 2),
      centerY + radius * normalizedGamesPlayed * math.sin(3 * angleIncrement - math.pi / 2),
    ));

    // Decisività (Vittorie Decisive Rate) - Usa decisiveWinRate
    final double normalizedDecisiveWinRate = _applyMinPlotRatio(stats.decisiveWinRate / maxDecisiveWinRate);
    points.add(Offset(
      centerX + radius * normalizedDecisiveWinRate * math.cos(4 * angleIncrement - math.pi / 2),
      centerY + radius * normalizedDecisiveWinRate * math.sin(4 * angleIncrement - math.pi / 2),
    ));

    // Disegna il poligono delle statistiche
    final Path path = Path();
    if (points.isNotEmpty) {
      path.moveTo(points[0].dx, points[0].dy);
      for (int i = 1; i < points.length; i++) {
        path.lineTo(points[i].dx, points[i].dy);
      }
      path.close();
    }

    canvas.drawPath(path, fillPaint);
    canvas.drawPath(path, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _SpidergramPainter oldDelegate) {
    // Ridisegna solo se le statistiche o i massimi sono cambiati
    return oldDelegate.stats.winRate != stats.winRate ||
        oldDelegate.stats.attackRating != stats.attackRating ||
        oldDelegate.stats.defenseRating != stats.defenseRating ||
        oldDelegate.stats.gamesPlayed != stats.gamesPlayed ||
        oldDelegate.stats.decisiveWinRate != stats.decisiveWinRate || // Modificato
        oldDelegate.maxWinRate != maxWinRate ||
        oldDelegate.maxAttackRating != maxAttackRating ||
        oldDelegate.maxDefenseRating != maxDefenseRating ||
        oldDelegate.maxGamesPlayed != maxGamesPlayed ||
        oldDelegate.maxDecisiveWinRate != maxDecisiveWinRate; // Modificato
  }
}
