import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../../../domain/models/insights/year_review.dart';
import '../../core/theme.dart';

/// So hoch bleibt eine Grafik auch bei großer Schrift.
const minYearGraphicHeight = 160.0;

/// Anteil des Teils [index] von [count] am Aufbau [progress]: Die Teile
/// beginnen nacheinander, höchstens 80 ms versetzt, und stehen am Ende alle.
double staggered(double progress, int index, int count) {
  const part = 1 / 3;
  // 80 ms von 900 ms Aufbau.
  const maxStep = 80 / 900;
  final start = count < 2
      ? 0.0
      : index * math.min(maxStep, (1 - part) / (count - 1));
  return Curves.easeOutCubic.transform(
    ((progress - start) / part).clamp(0.0, 1.0),
  );
}

/// Strahlenbild auf einer Nachtscheibe: Limette Kraft, Orange Cardio.
class YearRaysDisc extends StatelessWidget {
  const YearRaysDisc({required this.rays, super.key});

  final List<YearRay> rays;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1,
    child: DecoratedBox(
      decoration: const BoxDecoration(
        color: GainerYearReviewColors.night,
        shape: BoxShape.circle,
      ),
      child: FractionallySizedBox(
        widthFactor: 0.88,
        heightFactor: 0.88,
        child: CustomPaint(painter: YearRaysPainter(rays: rays, progress: 1)),
      ),
    ),
  );
}

/// Ein Strahl je Trainingstag im Kreis, Kraft innen, Cardio außen.
class YearRaysPainter extends CustomPainter {
  const YearRaysPainter({required this.rays, required this.progress});

  final List<YearRay> rays;
  final double progress;

  static const _innerShare = 0.28;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final inner = radius * _innerShare;
    final gap = 2 * math.pi * inner / math.max(1, rays.length);
    final paint = Paint()
      ..strokeWidth = (gap * 0.7).clamp(radius * 0.008, radius * 0.045);
    for (final (index, ray) in rays.indexed) {
      final grown = staggered(progress, index, rays.length);
      if (grown == 0) continue;
      final angle = 2 * math.pi * ray.turn - math.pi / 2;
      final direction = Offset(math.cos(angle), math.sin(angle));
      final length = (radius - inner) * ray.length * grown;
      final split = inner + length * ray.strengthShare;
      void line(double from, double to, Color color) {
        if (to - from < 0.01) return;
        canvas.drawLine(
          center + direction * from,
          center + direction * to,
          paint..color = color,
        );
      }

      line(inner, split, GainerYearReviewColors.lime);
      line(split, inner + length, GainerYearReviewColors.orange);
    }
  }

  @override
  bool shouldRepaint(YearRaysPainter old) =>
      old.progress != progress || old.rays != rays;
}

/// Eine Uhr je 24 Stunden, die letzte anteilig gefüllt.
class YearClocksPainter extends CustomPainter {
  const YearClocksPainter({
    required this.hours,
    required this.color,
    required this.progress,
  });

  final int hours;
  final Color color;
  final double progress;

  static const _hoursPerClock = 24;

  @override
  void paint(Canvas canvas, Size size) {
    final count = math.max(1, (hours / _hoursPerClock).ceil());
    final (columns, side) = _bestGrid(size, count);
    final rows = (count / columns).ceil();
    final top = (size.height - rows * side) / 2;
    for (var index = 0; index < count; index++) {
      final row = index ~/ columns;
      final inRow = math.min(columns, count - row * columns);
      final left = (size.width - inRow * side) / 2;
      _paintClock(
        canvas,
        Offset(left + (index % columns + 0.5) * side, top + (row + 0.5) * side),
        side * 0.44,
        share: math.min(1, (hours - index * _hoursPerClock) / _hoursPerClock),
        grown: staggered(progress, index, count),
      );
    }
  }

  void _paintClock(
    Canvas canvas,
    Offset center,
    double radius, {
    required double share,
    required double grown,
  }) {
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, radius * 0.05);
    canvas.drawCircle(center, radius, line);
    for (var tick = 0; tick < 12; tick++) {
      final angle = tick * math.pi / 6;
      final direction = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(
        center + direction * radius * 0.86,
        center + direction * radius,
        line,
      );
    }
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius * 0.76),
      -math.pi / 2,
      2 * math.pi * share * grown,
      true,
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(YearClocksPainter old) =>
      old.progress != progress || old.hours != hours || old.color != color;
}

/// Spaltenzahl mit den größten Quadraten für [count] Teile in [size].
(int, double) _bestGrid(Size size, int count) {
  var best = (1, 0.0);
  for (var columns = 1; columns <= count; columns++) {
    final rows = (count / columns).ceil();
    final side = math.min(size.width / columns, size.height / rows);
    if (side > best.$2) best = (columns, side);
  }
  return best;
}

/// Raster der Reihenfolge: ein Feld je Einheit, Lücken gestrichelt, eine
/// Spalte je Plan. Viele Durchgänge stehen in Bändern nebeneinander.
class YearOrderPainter extends CustomPainter {
  const YearOrderPainter({
    required this.card,
    required this.color,
    required this.progress,
  });

  final YearOrderCard card;
  final Color color;
  final double progress;

  static const _maxColumns = 7;

  /// Abstand zwischen Bändern in Feldbreiten.
  static const _bandGap = 0.8;

  static const _maxCell = 44.0;

  @override
  void paint(Canvas canvas, Size size) {
    final columns = math.min(card.planCount, _maxColumns);
    final linesPerRound = (card.planCount / columns).ceil();
    final rounds = ((card.firstSlot + card.cells.length) / card.planCount)
        .ceil();
    final (bands, cell) = _bestBands(size, columns, linesPerRound, rounds);
    final roundsPerBand = (rounds / bands).ceil();
    final bandWidth = (columns + _bandGap) * cell;
    final origin = Offset(
      (size.width - (bands * bandWidth - _bandGap * cell)) / 2,
      (size.height - roundsPerBand * linesPerRound * cell) / 2,
    );
    for (final (index, done) in card.cells.indexed) {
      final position = card.firstSlot + index;
      final round = position ~/ card.planCount;
      final slot = position % card.planCount;
      final offset = Offset(
        round ~/ roundsPerBand * bandWidth + slot % columns * cell,
        ((round % roundsPerBand) * linesPerRound + slot ~/ columns) * cell,
      );
      _paintCell(
        canvas,
        (origin + offset) & Size.square(cell),
        done: done,
        grown: staggered(progress, index, card.cells.length),
      );
    }
  }

  static (int, double) _bestBands(
    Size size,
    int columns,
    int linesPerRound,
    int rounds,
  ) {
    var best = (1, 0.0);
    for (var bands = 1; bands <= rounds; bands++) {
      final lines = (rounds / bands).ceil() * linesPerRound;
      final width = bands * (columns + _bandGap) - _bandGap;
      final cell = math.min(
        _maxCell,
        math.min(size.width / width, size.height / lines),
      );
      if (cell > best.$2) best = (bands, cell);
    }
    return best;
  }

  void _paintCell(
    Canvas canvas,
    Rect cell, {
    required bool done,
    required double grown,
  }) {
    if (grown == 0) return;
    final side = cell.width * 0.82;
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: cell.center,
        width: side * grown,
        height: side * grown,
      ),
      Radius.circular(side * 0.22),
    );
    if (done) {
      canvas.drawRRect(rect, Paint()..color = color);
      return;
    }
    final stroke = math.max(1.0, side * 0.06);
    final outline = Path()..addRRect(rect.deflate(stroke / 2));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    final dash = side * 0.16;
    for (final metric in outline.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 2 * dash) {
        canvas.drawPath(metric.extractPath(at, at + dash), paint);
      }
    }
  }

  @override
  bool shouldRepaint(YearOrderPainter old) =>
      old.progress != progress || old.card != card || old.color != color;
}

/// Ein Stapel je Training, eine Scheibe je Wiederholung.
class YearStacksPainter extends CustomPainter {
  const YearStacksPainter({
    required this.repetitions,
    required this.color,
    required this.progress,
  });

  final List<int> repetitions;
  final Color color;
  final double progress;

  static const _maxDisc = 22.0;

  @override
  void paint(Canvas canvas, Size size) {
    final column = size.width / repetitions.length;
    final highest = repetitions.fold(1, math.max);
    final step = math.min(_maxDisc, size.height / highest);
    final paint = Paint()..color = color;
    for (final (index, count) in repetitions.indexed) {
      final grown = staggered(progress, index, repetitions.length);
      final shown = (count * grown).round();
      final width = math.min(column * 0.78, 76.0);
      for (var disc = 0; disc < shown; disc++) {
        final rect = Rect.fromLTWH(
          index * column + (column - width) / 2,
          size.height - (disc + 1) * step,
          width,
          step * 0.8,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, Radius.circular(step * 0.3)),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(YearStacksPainter old) =>
      old.progress != progress ||
      old.repetitions != repetitions ||
      old.color != color;
}

/// Punkteverlauf des Körpergewichts ohne Skala und Wertung.
class YearWeightPainter extends CustomPainter {
  const YearWeightPainter({
    required this.points,
    required this.color,
    required this.progress,
  });

  /// Tag als Kalendertage seit dem ersten Punkt.
  final List<({int day, double weightKg})> points;
  final Color color;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    const radius = 5.0;
    final weights = [for (final point in points) point.weightKg];
    final low = weights.reduce(math.min);
    final range = math.max(0.1, weights.reduce(math.max) - low);
    final days = math.max(1, points.last.day);
    final area = Offset.zero & size;
    final inner = area.deflate(radius);
    final paint = Paint()..color = color;
    for (final (index, point) in points.indexed) {
      final grown = staggered(progress, index, points.length);
      canvas.drawCircle(
        Offset(
          inner.left + inner.width * point.day / days,
          inner.bottom - inner.height * (point.weightKg - low) / range,
        ),
        radius * grown,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(YearWeightPainter old) =>
      old.progress != progress || old.points != points || old.color != color;
}
