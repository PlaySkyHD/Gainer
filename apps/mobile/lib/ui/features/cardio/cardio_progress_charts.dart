import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

/// Ein Punkt einer Linie: [x] von 0 (links) bis 1 (rechts), [y] in Messeinheit.
class ChartPoint {
  const ChartPoint(this.x, this.y);

  final double x;
  final double y;
}

/// Eine Linie mit eigener y-Skala.
class ChartSeries {
  const ChartSeries({
    required this.points,
    required this.color,
    this.maxGap,
    this.dashed = false,
  });

  final List<ChartPoint> points;
  final Color color;

  /// Liegen zwei Punkte weiter als [maxGap] auseinander, bleibt die Linie
  /// dazwischen offen (Abschnitt ohne Daten). Ohne Wert durchgehend.
  final double? maxGap;

  /// Gestrichelt statt durchgezogen: die zweite Reihe eines Diagramms
  /// (Ruhepuls neben HRV, Spec 3.4). So unterscheiden sich die Reihen auch
  /// ohne Farbe.
  final bool dashed;
}

/// Liniendiagramm mit einer oder mehreren Reihen. Jede Reihe nutzt ihre eigene
/// y-Skala (Minimum bis Maximum mit Rand). Nur die erste Reihe beschriftet die
/// y-Achse, wenn [axisFormat] gesetzt ist.
class CardioLineChart extends StatelessWidget {
  const CardioLineChart({
    required this.series,
    required this.gridColor,
    required this.labelStyle,
    this.axisFormat,
    this.height = 140,
    this.semanticLabel,
    super.key,
  });

  final List<ChartSeries> series;
  final Color gridColor;
  final TextStyle labelStyle;
  final String Function(double value)? axisFormat;
  final double height;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => Semantics(
    label: semanticLabel,
    excludeSemantics: semanticLabel != null,
    child: SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: CardioLinePainter(
          series: series,
          gridColor: gridColor,
          labelStyle: labelStyle,
          axisFormat: axisFormat,
        ),
      ),
    ),
  );
}

/// Linien nach Spec 3.4: 2 pt, der letzte Punkt als 6 × 6-Quadrat. Ein
/// einzelner Punkt zwischen Lücken bekommt ein kleineres Quadrat, damit er
/// nicht verschwindet. Gestrichelte Reihen laufen in Strichen 6/4.
class CardioLinePainter extends CustomPainter {
  const CardioLinePainter({
    required this.series,
    required this.gridColor,
    required this.labelStyle,
    required this.axisFormat,
  });

  /// Breite der y-Achsenbeschriftung links (nur mit [axisFormat]).
  static const axisWidth = 40.0;

  /// Strichstärke der Linien.
  static const strokeWidth = 2.0;

  /// Seitenlänge des Quadrats auf dem letzten Punkt einer Reihe.
  static const lastPointSide = 6.0;

  /// Seitenlänge des Quadrats auf einem einzelnen Punkt zwischen Lücken.
  static const lonePointSide = 4.0;

  /// Strich und Lücke einer gestrichelten Reihe.
  static const dash = 6.0;
  static const dashGap = 4.0;

  final List<ChartSeries> series;
  final Color gridColor;
  final TextStyle labelStyle;
  final String Function(double value)? axisFormat;

  /// Wertebereich einer Reihe mit etwas Rand; bei konstanten Werten ±1.
  static ({double low, double high}) rangeOf(List<ChartPoint> points) {
    final values = [for (final point in points) point.y];
    if (values.isEmpty) return (low: 0, high: 1);
    final min = values.reduce(math.min);
    final max = values.reduce(math.max);
    final pad = max == min ? math.max(1, max.abs() * .05) : (max - min) * .15;
    return (low: min - pad, high: max + pad);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    const vertical = 8.0;
    final left = axisFormat == null ? 6.0 : axisWidth;
    final plot = Rect.fromLTRB(
      left,
      vertical,
      size.width - 6,
      size.height - vertical,
    );
    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = 0.5;
    for (final fraction in [0.0, 0.5, 1.0]) {
      final y = plot.bottom - plot.height * fraction;
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), grid);
    }
    for (var index = 0; index < series.length; index++) {
      final line = series[index];
      if (line.points.isEmpty) continue;
      final range = rangeOf(line.points);
      Offset at(ChartPoint point) => Offset(
        plot.left + plot.width * point.x,
        plot.bottom -
            plot.height * (point.y - range.low) / (range.high - range.low),
      );
      if (index == 0 && axisFormat != null) {
        _paintAxisLabels(canvas, plot, range, axisFormat!);
      }
      _paintLine(canvas, line, at);
    }
  }

  void _paintAxisLabels(
    Canvas canvas,
    Rect plot,
    ({double low, double high}) range,
    String Function(double value) format,
  ) {
    for (final fraction in [0.0, 0.5, 1.0]) {
      final value = range.low + (range.high - range.low) * fraction;
      final label = TextPainter(
        text: TextSpan(text: format(value), style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(
        canvas,
        Offset(
          axisWidth - label.width - 6,
          plot.bottom - plot.height * fraction - label.height / 2,
        ),
      );
    }
  }

  /// Ob zwischen Punkt [i] und seinem Vorgänger eine Lücke liegt.
  static bool _gapBefore(ChartSeries line, int i) {
    final maxGap = line.maxGap;
    return i > 0 &&
        maxGap != null &&
        line.points[i].x - line.points[i - 1].x > maxGap + 1e-9;
  }

  void _paintLine(
    Canvas canvas,
    ChartSeries line,
    Offset Function(ChartPoint point) at,
  ) {
    final points = line.points;
    final stroke = Paint()
      ..color = line.color
      ..strokeWidth = strokeWidth
      ..strokeCap = line.dashed ? StrokeCap.butt : StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final offset = at(points[i]);
      if (i == 0 || _gapBefore(line, i)) {
        path.moveTo(offset.dx, offset.dy);
      } else {
        path.lineTo(offset.dx, offset.dy);
      }
    }
    if (points.length > 1) {
      canvas.drawPath(line.dashed ? dashedPath(path) : path, stroke);
    }
    final fill = Paint()..color = line.color;
    for (var i = 0; i < points.length - 1; i++) {
      // Ein Punkt ohne Nachbarn auf beiden Seiten hätte keine Linie.
      final lone = (i == 0 || _gapBefore(line, i)) && _gapBefore(line, i + 1);
      if (lone) _square(canvas, at(points[i]), lonePointSide, fill);
    }
    if (points.isNotEmpty) {
      _square(canvas, at(points.last), lastPointSide, fill);
    }
  }

  static void _square(Canvas canvas, Offset center, double side, Paint fill) {
    canvas.drawRect(
      Rect.fromCenter(center: center, width: side, height: side),
      fill,
    );
  }

  /// Zerlegt [source] in Striche von [dash] pt mit [dashGap] pt Lücke.
  static Path dashedPath(Path source) {
    final dashed = Path();
    for (final metric in source.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = math.min(distance + dash, metric.length);
        dashed.addPath(metric.extractPath(distance, end), Offset.zero);
        distance = end + dashGap;
      }
    }
    return dashed;
  }

  @override
  bool shouldRepaint(covariant CardioLinePainter old) =>
      old.series != series ||
      old.gridColor != gridColor ||
      old.axisFormat != axisFormat;
}

/// Balken je Woche mit gestrichelter Ziellinie. Die Linie liegt in einer
/// schmalen Fuge in [surfaceColor] und bleibt so auch über Balken sichtbar;
/// ihre Beschriftung steht auf derselben Fläche.
class CardioWeeklyBars extends StatelessWidget {
  const CardioWeeklyBars({
    required this.values,
    required this.goal,
    required this.barColor,
    required this.currentColor,
    required this.goalColor,
    required this.surfaceColor,
    required this.labelStyle,
    this.height = 140,
    this.semanticLabel,
    super.key,
  });

  /// Minuten je Woche, älteste zuerst; der letzte Balken ist die laufende Woche.
  final List<int> values;
  final int goal;
  final Color barColor;
  final Color currentColor;
  final Color goalColor;

  /// Fläche hinter dem Diagramm (Karte) für Fuge und Beschriftung.
  final Color surfaceColor;
  final TextStyle labelStyle;
  final double height;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => Semantics(
    label: semanticLabel,
    excludeSemantics: semanticLabel != null,
    child: SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: CardioWeeklyBarsPainter(
          values: values,
          goal: goal,
          barColor: barColor,
          currentColor: currentColor,
          goalColor: goalColor,
          surfaceColor: surfaceColor,
          labelStyle: labelStyle,
        ),
      ),
    ),
  );
}

class CardioWeeklyBarsPainter extends CustomPainter {
  const CardioWeeklyBarsPainter({
    required this.values,
    required this.goal,
    required this.barColor,
    required this.currentColor,
    required this.goalColor,
    required this.surfaceColor,
    required this.labelStyle,
  });

  final List<int> values;
  final int goal;
  final Color barColor;
  final Color currentColor;
  final Color goalColor;
  final Color surfaceColor;
  final TextStyle labelStyle;

  /// Obere Grenze der y-Achse: Ziel oder größter Balken, mit Luft darüber.
  static double maxOf(List<int> values, int goal) =>
      math.max(goal, values.isEmpty ? 0 : values.reduce(math.max)) * 1.2;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || values.isEmpty) return;
    const gap = 8.0;
    final top = labelStyle.fontSize ?? 12;
    final plot = Rect.fromLTRB(0, top + 2, size.width, size.height);
    final maxValue = maxOf(values, goal);
    final barWidth = (plot.width - gap * (values.length - 1)) / values.length;
    for (var i = 0; i < values.length; i++) {
      final barHeight = plot.height * values[i] / maxValue;
      final x = plot.left + i * (barWidth + gap);
      final rect = RRect.fromRectAndCorners(
        Rect.fromLTWH(
          x,
          plot.bottom - math.max(barHeight, values[i] > 0 ? 2 : 0),
          barWidth,
          math.max(barHeight, values[i] > 0 ? 2 : 0),
        ),
        topLeft: const Radius.circular(4),
        topRight: const Radius.circular(4),
      );
      canvas.drawRRect(
        rect,
        Paint()..color = i == values.length - 1 ? currentColor : barColor,
      );
    }
    // Ziellinie gestrichelt mit Beschriftung. Über Balken verschwände sie
    // (1,1:1 auf dem Akzent); eine Fuge in der Kartenfarbe hält sie sichtbar.
    final y = plot.bottom - plot.height * goal / maxValue;
    canvas.drawLine(
      Offset(plot.left, y),
      Offset(plot.right, y),
      Paint()
        ..color = surfaceColor
        ..strokeWidth = 4.5,
    );
    final dash = Paint()
      ..color = goalColor
      ..strokeWidth = 1.5;
    for (var x = plot.left; x < plot.right; x += 8) {
      canvas.drawLine(
        Offset(x, y),
        Offset(math.min(x + 4, plot.right), y),
        dash,
      );
    }
    final label = TextPainter(
      text: TextSpan(text: 'Ziel $goal min', style: labelStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    final at = Offset(plot.left, math.max(0, y - label.height - 2));
    // Liegt die Beschriftung auf einem Balken, steht sie auf Kartenfarbe.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(at.dx, at.dy, label.width + 4, label.height),
        const Radius.circular(3),
      ),
      Paint()..color = surfaceColor,
    );
    label.paint(canvas, at);
  }

  @override
  bool shouldRepaint(covariant CardioWeeklyBarsPainter old) =>
      old.values != values ||
      old.goal != goal ||
      old.barColor != barColor ||
      old.currentColor != currentColor ||
      old.goalColor != goalColor ||
      old.surfaceColor != surfaceColor;
}
