// lib/widgets/elo_history_chart.dart
// Questo file contiene il widget Flutter per visualizzare la cronologia Elo di un giocatore.

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:sportify/config/app_theme.dart';
import 'package:sportify/models/elo_history_point.dart'; // Contiene EloHistoryPoint
// ignore: depend_on_referenced_packages
import 'package:collection/collection.dart'; // Importa questa libreria per DeepCollectionEquality

// ──────────────────────────────────────────────────────────────────────────────
//   WIDGET DEL CHART
// ──────────────────────────────────────────────────────────────────────────────

typedef XLabelBuilder = String Function(int index, int total);
typedef OnPointTap = void Function(int index, EloHistoryPoint point);

class UserEloHistoryChart extends StatefulWidget {
  final List<EloHistoryPoint> history;

  // Opzioni di visualizzazione
  final bool useAutoRange; // Calcola min/max dai dati con padding
  final double autoRangePaddingFraction; // Es. 0.08 = 8% del range
  final bool showPoints; // Mostra i punti individuali sul grafico
  final bool smooth; // Usa la spline Catmull–Rom se >=3 punti
  final bool showGridY; // Mostra la griglia orizzontale sull'asse Y
  final bool fillAreas; // Riempie l'area sotto la linea rispetto alle referenceLines
  final List<int> referenceLines; // Linee orizzontali di riferimento (es. [500])

  // Opzioni di animazione
  final bool animate; // Abilita l'animazione di disegno
  final Duration animationDuration; // Durata dell'animazione
  final Curve animationCurve; // Curva dell'animazione

  // Opzioni di interazione
  final OnPointTap? onPointTap; // Callback quando un punto viene toccato
  final double hitTestRadius; // Raggio per il rilevamento del tap sui punti
  final bool highlightOnTap; // Evidenzia il punto toccato

  // Etichette dell'asse X
  final XLabelBuilder? xLabelsBuilder; // Builder personalizzato per le etichette X (se null, mostra 1 e N)

  // Costruttore base (history già costruita e ordinata cronologicamente)
  const UserEloHistoryChart({
    super.key,
    required this.history,
    this.useAutoRange = true,
    this.autoRangePaddingFraction = 0.08,
    this.showPoints = true,
    this.smooth = true,
    this.showGridY = true,
    this.fillAreas = true,
    this.referenceLines = const [500],
    this.animate = true,
    this.animationDuration = const Duration(milliseconds: 900),
    this.animationCurve = Curves.easeInOutCubic,
    this.onPointTap,
    this.hitTestRadius = 14.0,
    this.highlightOnTap = true,
    this.xLabelsBuilder,
  });

  /// Factory comoda per creare il grafico direttamente da una lista di match JSON
  /// e un oggetto `Player` che contiene il punteggio attuale per uno sport specifico.
  factory UserEloHistoryChart.fromMatches({
    Key? key,
    required List<Map<String, dynamic>> rawMatches,
    required Player player,
    required String sport, // Parametro per specificare lo sport
    bool includeMatchesWherePlayerDidNotPlay = false,
    // Opzioni del chart esposte per la personalizzazione
    bool useAutoRange = true,
    double autoRangePaddingFraction = 0.08,
    bool showPoints = true,
    bool smooth = true,
    bool showGridY = true,
    bool fillAreas = true,
    List<int> referenceLines = const [500],
    bool animate = true,
    Duration animationDuration = const Duration(milliseconds: 900),
    Curve animationCurve = Curves.easeInOutCubic,
    OnPointTap? onPointTap,
    double hitTestRadius = 14.0,
    bool highlightOnTap = true,
    XLabelBuilder? xLabelsBuilder,
  }) {
    final matches = rawMatches.map((j) => MatchEntry.fromJson(j)).toList();
    
    // Utilizza EloHistoryManager per ottenere la cronologia specifica dello sport
    final hist = EloHistoryManager.getPlayerSportEloHistory(
      player: player,
      sport: sport,
      allMatches: matches,
      includeMatchesWherePlayerDidNotPlay: includeMatchesWherePlayerDidNotPlay,
    );

    return UserEloHistoryChart(
      key: key,
      history: hist,
      useAutoRange: useAutoRange,
      autoRangePaddingFraction: autoRangePaddingFraction,
      showPoints: showPoints,
      smooth: smooth,
      showGridY: showGridY,
      fillAreas: fillAreas,
      referenceLines: referenceLines,
      animate: animate,
      animationDuration: animationDuration,
      animationCurve: animationCurve,
      onPointTap: onPointTap,
      hitTestRadius: hitTestRadius,
      highlightOnTap: highlightOnTap,
      xLabelsBuilder: xLabelsBuilder,
    );
  }

  @override
  State<UserEloHistoryChart> createState() => _UserEloHistoryChartState();
}

class _UserEloHistoryChartState extends State<UserEloHistoryChart>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;
  int? _highlightedIndex;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.animationDuration);
    _animation = CurvedAnimation(parent: _controller, curve: widget.animationCurve);

    if (widget.animate) {
      _controller.forward();
    } else {
      _controller.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(covariant UserEloHistoryChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Se la lunghezza della cronologia cambia o l'ultimo valore Elo cambia,
    // riavvia l'animazione per riflettere i nuovi dati.
    if (oldWidget.history.length != widget.history.length ||
        (widget.history.isNotEmpty && oldWidget.history.isNotEmpty &&
            (oldWidget.history.last.eloValue != widget.history.last.eloValue))) {
      if (widget.animate) {
        _controller.forward(from: 0);
      } else {
        _controller.value = 1.0;
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.history.isEmpty) {
      return const Center(
        child: Text(
          'Nessuna cronologia Elo disponibile.',
          style: TextStyle(color: AppColors.white, fontSize: 14),
        ),
      );
    }

    return RepaintBoundary(
      child: LayoutBuilder(
        builder: (context, constraints) {
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (details) {
              // Utilizza la posizione locale del tap per il hit test
              final hitIndex = _hitTestPoint(details.localPosition, constraints.biggest);
              if (hitIndex != null) {
                if (widget.highlightOnTap) {
                  setState(() => _highlightedIndex = hitIndex);
                }
                widget.onPointTap?.call(hitIndex, widget.history[hitIndex]);
              }
            },
            child: AnimatedBuilder(
              animation: _animation,
              builder: (context, _) {
                return CustomPaint(
                  size: Size.infinite,
                  painter: _UserEloHistoryPainter(
                    history: widget.history,
                    useAutoRange: widget.useAutoRange,
                    autoRangePaddingFraction: widget.autoRangePaddingFraction,
                    showPoints: widget.showPoints,
                    smooth: widget.smooth,
                    showGridY: widget.showGridY,
                    fillAreas: widget.fillAreas,
                    referenceLines: widget.referenceLines,
                    progress: _animation.value,
                    highlightedIndex: _highlightedIndex,
                    xLabelsBuilder: widget.xLabelsBuilder,
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }

  /// Esegue un hit test per determinare quale punto del grafico è stato toccato.
  /// Restituisce l'indice del punto se si trova entro il `hitTestRadius`, altrimenti null.
  /// Questa versione semplificata controlla solo la distanza sull'asse X.
  int? _hitTestPoint(Offset localPos, Size size) {
    const double internalMargin = 10.0;
    final double left = internalMargin;
    final double right = size.width - internalMargin;
    final double drawableWidth = right - left;

    final int n = widget.history.length;
    if (n == 0) return null;

    double bestDist = double.infinity;
    int? bestIndex;

    for (int i = 0; i < n; i++) {
      final double t = (n == 1) ? 0.5 : i / (n - 1);
      final double x = left + drawableWidth * t;
      
      final double dx = (localPos.dx - x).abs(); // Distanza solo sull'asse X
      if (dx < bestDist) {
        bestDist = dx;
        bestIndex = i;
      }
    }

    // Restituisci il punto solo se la distanza sull'asse X è entro il raggio di hit test
    return (bestIndex != null && bestDist <= widget.hitTestRadius) ? bestIndex : null;
  }
}

class _UserEloHistoryPainter extends CustomPainter {
  final List<EloHistoryPoint> history;

  final bool useAutoRange;
  final double autoRangePaddingFraction;
  final bool showPoints;
  final bool smooth;
  final bool showGridY;
  final bool fillAreas;
  final List<int> referenceLines;

  final double progress; // [0..1]
  final int? highlightedIndex;
  final XLabelBuilder? xLabelsBuilder;

  _UserEloHistoryPainter({
    required this.history,
    required this.useAutoRange,
    required this.autoRangePaddingFraction,
    required this.showPoints,
    required this.smooth,
    required this.showGridY,
    required this.fillAreas,
    required this.referenceLines,
    required this.progress,
    required this.highlightedIndex,
    required this.xLabelsBuilder,
  });

  static const double _internalMargin = 10.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (history.isEmpty) return;

    final Paint axisPaint = Paint()
      ..color = AppColors.white.withOpacity(0.5)
      ..strokeWidth = 1.0;

    final Paint linePaint = Paint()
      ..color = AppColors.azure
      ..strokeWidth = 3.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final Paint pointPaint = Paint()
      ..color = AppColors.lightBlue
      ..style = PaintingStyle.stroke;

    final Paint highlightPaint = Paint()
      ..color = AppColors.white
      ..style = PaintingStyle.fill;

    final Paint gridPaint = Paint()
      ..color = AppColors.white.withOpacity(0.15)
      ..strokeWidth = 1.0;

    final Paint refLinePaint = Paint()
      ..color = AppColors.white.withOpacity(0.7)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    final Paint fillAbovePaint = Paint()
      ..color = AppColors.gold.withOpacity(0.20)
      ..style = PaintingStyle.fill;

    final Paint fillBelowPaint = Paint()
      ..color = AppColors.red.withOpacity(0.30)
      ..style = PaintingStyle.fill;

    final double left = _internalMargin;
    final double right = size.width - _internalMargin;
    final double top = _internalMargin;
    final double bottom = size.height - _internalMargin;
    final double drawableWidth = right - left;
    final double drawableHeight = bottom - top;

    // Assi
    canvas.drawLine(Offset(left, bottom), Offset(right, bottom), axisPaint);
    canvas.drawLine(Offset(left, top), Offset(left, bottom), axisPaint);

    // Range dinamico
    int dataMin = history.map((e) => e.eloValue).reduce(math.min);
    int dataMax = history.map((e) => e.eloValue).reduce(math.max);
    int yMin = dataMin;
    int yMax = dataMax;
    if (useAutoRange) {
      int range = (dataMax - dataMin).abs();
      range = range <= 0 ? 1 : range;
      final pad = (range * autoRangePaddingFraction).round().clamp(3, 100);
      yMin = dataMin - pad;
      yMax = dataMax + pad;
    }

    final int eloRange = (yMax - yMin).clamp(1, 1 << 30);

    /// Mappa un valore Elo a una coordinata Y sullo schermo.
    double mapY(num elo) {
      return bottom - drawableHeight * ((elo - yMin) / eloRange);
    }

    // Punti della cronologia mappati alle coordinate dello schermo
    final int n = history.length;
    final List<Offset> points = List.generate(n, (i) {
      final double t = (n == 1) ? 0.5 : i / (n - 1);
      final double x = left + drawableWidth * t;
      final double y = mapY(history[i].eloValue);
      return Offset(x, y);
    });

    // Path storico: spline Catmull-Rom o polilinea
    Path fullPath;
    if (points.length >= 3 && smooth) {
      fullPath = _catmullRomCentripetal(points);
    } else {
      fullPath = _polylinePath(points);
    }

    // Animazione: estrai la porzione del path in base al progresso
    final Path animatedPath = _extractPathPortion(fullPath, progress);

    // Griglia Y + etichette "nice"
    if (showGridY) {
      _drawGridY(canvas, size, yMin.toDouble(), yMax.toDouble(), gridPaint, const TextStyle(color: AppColors.white, fontSize: 10), left, right, top, bottom, mapY);
    }

    // Linee di riferimento + riempimento tramite clip
    for (final ref in referenceLines) {
      if (ref < yMin || ref > yMax) continue; // Non disegnare linee fuori dal range visibile
      final yRef = mapY(ref);
      canvas.drawLine(Offset(left, yRef), Offset(right, yRef), refLinePaint);
      final tp = TextPainter(
        text: TextSpan(text: '$ref Elo', style: const TextStyle(color: AppColors.white, fontSize: 10)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(left + 5, yRef - tp.height - 2));

      if (fillAreas && progress > 0) {
        _fillAreasWithClip(canvas, size, animatedPath, yRef, fillAbovePaint, fillBelowPaint, left, right);
      }
    }

    // Disegna la linea animata del grafico
    canvas.drawPath(animatedPath, linePaint);

    // Disegna i punti individuali
    if (showPoints) {
      for (final p in points) {
        canvas.drawCircle(p, 4.0, pointPaint);
      }
    }

    // Disegna l'highlight e il tooltip per il punto selezionato
    if (highlightedIndex != null && highlightedIndex! >= 0 && highlightedIndex! < points.length) {
      final p = points[highlightedIndex!];
      canvas.drawCircle(p, 6.0, highlightPaint); // Cerchio di highlight
      final idx = highlightedIndex! + 1;
      final value = history[highlightedIndex!].eloValue;
      final label = 'G$idx  •  $value'; // Etichetta per il tooltip
      _paintLabelBubble(canvas, label, p + const Offset(8, -24)); // Posiziona il tooltip

      // Linee a croce per il punto evidenziato
      final crossPaint = Paint()
        ..color = AppColors.white.withOpacity(0.3)
        ..strokeWidth = 1.0;
      canvas.drawLine(Offset(p.dx, top), Offset(p.dx, bottom), crossPaint);
      canvas.drawLine(Offset(left, p.dy), Offset(right, p.dy), crossPaint);
    }

    // Etichette dell'asse X (primo e ultimo punto)
    _paintXAxisLabels(canvas, left, bottom, right, n);
  }

  @override
  bool shouldRepaint(covariant _UserEloHistoryPainter old) {
    // Ridisegna solo se le proprietà rilevanti sono cambiate
    if (old.useAutoRange != useAutoRange || old.autoRangePaddingFraction != autoRangePaddingFraction) return true;
    if (old.showPoints != showPoints || old.smooth != smooth || old.showGridY != showGridY || old.fillAreas != fillAreas) return true;
    // Utilizza ListEquality per un confronto profondo delle liste di interi
    if (!const ListEquality<int>().equals(old.referenceLines, referenceLines)) return true;
    if (old.progress != progress) return true; // Cambiamento nell'animazione
    if (old.highlightedIndex != highlightedIndex) return true; // Punto evidenziato cambiato
    if (old.history.length != history.length) return true; // Lunghezza della cronologia cambiata
    // Controlla se l'ultimo valore Elo è cambiato (utile per aggiornamenti incrementali)
    if (history.isNotEmpty && old.history.isNotEmpty && old.history.last.eloValue != history.last.eloValue) return true;
    return false; // Altrimenti, non ridisegnare
  }

  // ── Helpers di disegno ──────────────────────────────────────────────────────

  /// Crea un Path da una lista di punti usando una semplice polilinea.
  Path _polylinePath(List<Offset> pts) {
    final p = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (int i = 1; i < pts.length; i++) {
      p.lineTo(pts[i].dx, pts[i].dy);
    }
    return p;
  }

  /// Crea un Path da una lista di punti usando una spline Catmull-Rom centripeta.
  /// Questa funzione genera curve più morbide tra i punti.
  Path _catmullRomCentripetal(List<Offset> pts) {
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    const double alpha = 0.5; // Parametro per la spline centripeta

    // Helper per ottenere un punto, gestendo gli indici fuori limite
    Offset P(int i) => pts[i.clamp(0, pts.length - 1)];

    for (int i = 0; i < pts.length - 1; i++) {
      final p0 = P(i - 1), p1 = P(i), p2 = P(i + 1), p3 = P(i + 2);
      
      // Calcola i termini per le tangenti
      final t01 = math.pow((p1 - p0).distance, alpha).toDouble();
      final t12 = math.pow((p2 - p1).distance, alpha).toDouble();
      final t23 = math.pow((p3 - p2).distance, alpha).toDouble();

      // Calcola le tangenti (m1 e m2)
      final m1 = (p2 - p0) * (t12 / (t01 + t12));
      final m2 = (p3 - p1) * (t12 / (t12 + t23));

      // Calcola i punti di controllo per la curva di Bezier cubica
      final cp1 = p1 + m1 / 3.0;
      final cp2 = p2 - m2 / 3.0;
      
      // Aggiunge la curva cubica al path
      path.cubicTo(cp1.dx, cp1.dy, cp2.dx, cp2.dy, p2.dx, p2.dy);
    }
    return path;
  }

  /// Estrae una porzione di un Path esistente, utile per animazioni di "draw-on".
  /// `t` è il progresso dell'animazione (da 0.0 a 1.0).
  Path _extractPathPortion(Path src, double t) {
    t = t.clamp(0.0, 1.0);
    if (t <= 0) return Path(); // Nessuna porzione da disegnare
    if (t >= 1) return src; // Disegna l'intero path

    final Path out = Path();
    double totalLength = 0.0;
    // Calcola la lunghezza totale del path
    for (final m in src.computeMetrics()) {
      totalLength += m.length;
    }
    final targetLength = totalLength * t; // Lunghezza del path da disegnare

    double accumulatedLength = 0.0;
    // Estrai segmenti del path fino a raggiungere la lunghezza target
    for (final metric in src.computeMetrics()) {
      final remainingLengthToDraw = targetLength - accumulatedLength;
      if (remainingLengthToDraw <= 0) break; // Abbiamo già disegnato abbastanza

      final lengthToTake = remainingLengthToDraw.clamp(0.0, metric.length);
      out.addPath(metric.extractPath(0, lengthToTake), Offset.zero);
      accumulatedLength += lengthToTake;
      if (accumulatedLength >= targetLength) break; // Raggiunto il target
    }
    return out;
  }

  /// Riempie le aree sopra e sotto una linea di riferimento usando il clipping.
  void _fillAreasWithClip(
    Canvas canvas,
    Size size,
    Path historyPath,
    double yRef,
    Paint fillAbove,
    Paint fillBelow,
    double left,
    double right,
  ) {
    // Crea un path chiuso che include la cronologia e la linea di riferimento
    final Path closedToBaseline = Path()
      ..addPath(historyPath, Offset.zero)
      ..lineTo(right, yRef)
      ..lineTo(left, yRef)
      ..close();

    // Riempie l'area sopra la linea di riferimento
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(left, 0, right, yRef)); // Clipa sopra la linea
    canvas.drawPath(closedToBaseline, fillAbove);
    canvas.restore();

    // Riempie l'area sotto la linea di riferimento
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(left, yRef, right, size.height)); // Clipa sotto la linea
    canvas.drawPath(closedToBaseline, fillBelow);
    canvas.restore();
  }

  /// Disegna le etichette sull'asse X (inizio e fine del grafico).
  void _paintXAxisLabels(Canvas canvas, double left, double bottom, double right, int n) {
    final style = const TextStyle(color: AppColors.white, fontSize: 10);

    String leftLabel;
    String rightLabel;
    // Usa il builder personalizzato se fornito, altrimenti usa gli indici
    if (xLabelsBuilder != null) {
      leftLabel = xLabelsBuilder!(0, n);
      rightLabel = xLabelsBuilder!(n - 1, n);
    } else {
      leftLabel = '1';
      rightLabel = '$n';
    }

    // Disegna l'etichetta sinistra
    final tpLeft = TextPainter(
      text: TextSpan(text: leftLabel, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    tpLeft.paint(canvas, Offset(left, bottom + 5));

    // Disegna l'etichetta destra
    final tpRight = TextPainter(
      text: TextSpan(text: rightLabel, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    tpRight.paint(canvas, Offset(right - tpRight.width, bottom + 5));
  }

  /// Disegna le linee della griglia orizzontale e le etichette dei valori Y.
  void _drawGridY(
    Canvas canvas,
    Size size,
    double minYVal,
    double maxYVal,
    Paint gridPaint,
    TextStyle labelStyle,
    double left,
    double right,
    double top,
    double bottom,
    double Function(num) mapY,
  ) {
    final range = (maxYVal - minYVal).abs();
    // Calcola un "passo" appropriato per le linee della griglia per avere ~4 linee
    final step = _niceStep(range / 4);
    
    // Disegna le linee e le etichette per ogni passo
    for (double v = (minYVal / step).ceil() * step; v <= maxYVal + 1e-6; v += step) {
      final y = mapY(v);
      canvas.drawLine(Offset(left, y), Offset(right, y), gridPaint);
      final tp = TextPainter(
        text: TextSpan(text: v.round().toString(), style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(left - tp.width - 6, y - tp.height / 2));
    }
  }

  /// Calcola un "bel" passo per la griglia (es. 1, 2, 5, 10, 20, 50...).
  double _niceStep(double raw) {
    raw = raw <= 0 ? 1 : raw;
    final exp = math.pow(10, (math.log(raw) / math.ln10).floor());
    final f = raw / exp;
    double nf = (f < 1.5)
        ? 1
        : (f < 3)
            ? 2
            : (f < 7)
                ? 5
                : 10;
    return nf * exp;
  }

  /// Disegna una bolla con testo (tooltip).
  void _paintLabelBubble(Canvas canvas, String text, Offset pos) {
    const padding = EdgeInsets.symmetric(horizontal: 8, vertical: 4);
    final tp = TextPainter(
      text: TextSpan(style: const TextStyle(color: Colors.black87, fontSize: 11), text: text),
      textDirection: TextDirection.ltr,
    )..layout();
    final r = RRect.fromRectAndRadius(
      Rect.fromLTWH(pos.dx, pos.dy, tp.width + padding.horizontal, tp.height + padding.vertical),
      const Radius.circular(8),
    );
    final bubblePaint = Paint()..color = Colors.white.withOpacity(0.9);
    canvas.drawRRect(r, bubblePaint);
    tp.paint(canvas, Offset(pos.dx + padding.left, pos.dy + padding.top));
  }
}
