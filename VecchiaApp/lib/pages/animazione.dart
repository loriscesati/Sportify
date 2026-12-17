// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import '../config/app_theme.dart'; // Corretto casing
import 'dart:ui'; // Importa per PathMetric e altre classi UI

class AnimatedPodium extends StatefulWidget {
  // Aggiungiamo i parametri width e height
  final double widgetWidth;
  final double widgetHeight;

  const AnimatedPodium({
    super.key,
    required this.widgetWidth,
    required this.widgetHeight,
  });

  @override
  State<AnimatedPodium> createState() => _AnimatedPodiumState();
}

class _AnimatedPodiumState extends State<AnimatedPodium> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true); // Animazione avanti e indietro

    _animation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut)
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Ora AnimatedPodium riceve la sua dimensione direttamente dal genitore
    return SizedBox(
      width: widget.widgetWidth,
      height: widget.widgetHeight,
      child: AnimatedBuilder(
        animation: _animation,
        builder: (context, child) {
          return CustomPaint(
            painter: PodiumPainter(progress: _animation.value, widgetSize: Size(widget.widgetWidth, widget.widgetHeight)),
          );
        },
      ),
    );
  }
}

class PodiumPainter extends CustomPainter {
  final double progress; // progress da 0 a 1, posizione laser
  final Size widgetSize; // La dimensione effettiva del widget CustomPaint

  // Variabili per il caching
  Path? _cachedPodioPath;
  List<PathMetric>? _cachedMetrics;
  double? _cachedTotalLength;
  Size? _lastCalculatedSize; // Per tenere traccia dell'ultima dimensione per cui è stata calcolata la cache

  PodiumPainter({required this.progress, required this.widgetSize});

  // Metodo per creare il percorso del podio
  Path _createPodiumPath(Size size) {
    const double f = 80;
    // Le coordinate sono normalizzate a una base 600x300 (nuova altezza di riferimento)
    const double refWidth = 600;
    const double refHeight = 200 + f; // Altezza di riferimento aumentata a 300 (200+80=280)

    final double scaleX = size.width / refWidth;
    final double scaleY = size.height / refHeight;

    Path path = Path();
    // Tutte le coordinate Y sono state traslate di +f (80)
    path.moveTo(1 * scaleX, (200 + f) * scaleY);
    path.lineTo(598 * scaleX, (200 + f) * scaleY);
    path.lineTo(598 * scaleX, (170 + f) * scaleY);
    path.lineTo(585 * scaleX, (170 + f) * scaleY);
    path.quadraticBezierTo(580 * scaleX, (165 + f) * scaleY, 580 * scaleX, (170 + f) * scaleY);
    path.lineTo(580 * scaleX, (145 + f) * scaleY);
    path.quadraticBezierTo(580 * scaleX, (140 + f) * scaleY, 575 * scaleX, (140 + f) * scaleY);
    path.lineTo(425 * scaleX, (140 + f) * scaleY);
    path.quadraticBezierTo(420 * scaleX, (140 + f) * scaleY, 420 * scaleX, (145 + f) * scaleY);
    path.lineTo(420 * scaleX, (165 + f) * scaleY);
    path.quadraticBezierTo(420 * scaleX, (170 + f) * scaleY, 415 * scaleX, (170 + f) * scaleY);
    path.lineTo(405 * scaleX, (170 + f) * scaleY);
    path.quadraticBezierTo(400 * scaleX, (170 + f) * scaleY, 400 * scaleX, (165 + f) * scaleY);
    path.lineTo(400 * scaleX, (5 + f) * scaleY);
    path.quadraticBezierTo(400 * scaleX, (2 + f) * scaleY, 395 * scaleX, (2 + f) * scaleY);
    path.lineTo(205 * scaleX, (2 + f) * scaleY);
    path.quadraticBezierTo(200 * scaleX, (2 + f) * scaleY, 200 * scaleX, (5 + f) * scaleY);
    path.lineTo(200 * scaleX, (165 + f) * scaleY);
    path.quadraticBezierTo(200 * scaleX, (170 + f) * scaleY, 195 * scaleX, (170 + f) * scaleY);
    path.lineTo(185 * scaleX, (170 + f) * scaleY);
    path.quadraticBezierTo(180 * scaleX, (170 + f) * scaleY, 180 * scaleX, (165 + f) * scaleY);
    path.lineTo(180 * scaleX, (105 + f) * scaleY);
    path.quadraticBezierTo(180 * scaleX, (100 + f) * scaleY, 175 * scaleX, (100 + f) * scaleY);
    path.lineTo(25 * scaleX, (100 + f) * scaleY);
    path.quadraticBezierTo(20 * scaleX, (100 + f) * scaleY, 20 * scaleX, (105 + f) * scaleY);
    path.lineTo(20 * scaleX, (165 + f) * scaleY);
    path.quadraticBezierTo(20 * scaleX, (170 + f) * scaleY, 15 * scaleX, (170 + f) * scaleY);
    path.lineTo(2 * scaleX, (170 + f) * scaleY);
    path.lineTo(2 * scaleX, (200 + f) * scaleY);
    path.close();
    return path;
}

  // Metodo per calcolare o recuperare dalla cache il percorso del podio centrato e le sue metriche
  void _ensurePodiumPathCalculated(Size size) {
    if (_lastCalculatedSize != size || _cachedPodioPath == null) {
      // debugPrint('Recalculating podium path for size: $size');
      Path rawPath = _createPodiumPath(size);
      _cachedPodioPath = Path.from(rawPath);
      final Rect pathBounds = _cachedPodioPath!.getBounds(); // Usa ! perché è garantito non nullo dopo Path.from
      final Offset offset = Offset(
        (size.width - pathBounds.width) / 2 - pathBounds.left,
        (size.height - pathBounds.height) / 2 - pathBounds.top,
      );
      _cachedPodioPath!.shift(offset); // Sposta il path per centrarlo

      _cachedMetrics = _cachedPodioPath!.computeMetrics().toList();
      _cachedTotalLength = _cachedMetrics!.fold<double>(0, (sum, m) => sum + m.length);
      _lastCalculatedSize = size;
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    _ensurePodiumPathCalculated(size); // Assicurati che il path e le metriche siano calcolati/caching

    final basePaint = Paint()
      ..color = AppColors.lightBlue.withOpacity(0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final laserPaint = Paint()
      // Modifiche per un aspetto più moderno e meno giocoso
      ..color = AppColors.azure//.withOpacity(0.7) // Colore bianco più tenue
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6 // Spessore ridotto da 6 a 4
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3); // Meno sfocatura (da 8 a 4)

    // Usa il path del podio dalla cache
    canvas.drawPath(_cachedPodioPath!, basePaint);

    const double laserSegmentFraction = 0.1;
    final double laserLength = _cachedTotalLength! * laserSegmentFraction;

    final double laserStart = _cachedTotalLength! * progress;
    final double laserEnd = (laserStart + laserLength) % _cachedTotalLength!;

    Path laserPath = Path();

    double currentLength = 0;

    for (final metric in _cachedMetrics!) { // Usa le metriche dalla cache
      final double metricLength = metric.length;

      if (laserEnd >= laserStart) {
        if (laserStart < currentLength + metricLength && laserEnd > currentLength) {
          final double startInMetric = (laserStart > currentLength) ? (laserStart - currentLength) : 0.0;
          final double endInMetric = (laserEnd < currentLength + metricLength) ? (laserEnd - currentLength) : metricLength;
          if (startInMetric < endInMetric) {
             laserPath.addPath(metric.extractPath(startInMetric, endInMetric), Offset.zero);
          }
        }
      } else {
        if (laserStart < currentLength + metricLength) {
          final double startInMetric = (laserStart > currentLength) ? (laserStart - currentLength) : 0.0;
          laserPath.addPath(metric.extractPath(startInMetric, metricLength), Offset.zero);
        }
        if (laserEnd > currentLength) {
          final double endInMetric = (laserEnd < currentLength + metricLength) ? (laserEnd - currentLength) : metricLength;
          if (0.0 < endInMetric) {
            laserPath.addPath(metric.extractPath(0, endInMetric), Offset.zero);
          }
        }
      }
      currentLength += metricLength;
    }

    canvas.drawPath(laserPath, laserPaint);
  }

  @override
  bool shouldRepaint(covariant PodiumPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.widgetSize != widgetSize;
}
