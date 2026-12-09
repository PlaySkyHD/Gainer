import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../../../domain/models/cardio/cardio_session.dart';
import '../../../domain/models/cardio/cardio_template.dart';
import '../../core/theme.dart';
import '../training/training_format.dart';
import 'cardio_format.dart';
import 'cardio_progress_charts.dart';

/// Pulskurve einer Einheit mit Zielbereich als Band, bei einer Vorlage als
/// Stufen je Phase ([phases] ersetzt dann [zone]). Werte ohne Signal (0)
/// unterbrechen die Linie. Die Linie steht in Textfarbe mit 2 pt, der
/// letzte Wert als 6 × 6-Quadrat (Spec 3.4). Pausen liegen grau hinterlegt
/// über ihrem Zeitraum, der Puls darin ist gestrichelt; die x-Achse zeigt
/// die Uhrzeit, Phasen-Offsets (aktive Zeit) werden darauf verschoben.
class CardioHeartRateChart extends StatelessWidget {
  const CardioHeartRateChart({
    required this.heartRateBpm,
    required this.sampleIntervalSeconds,
    required this.zone,
    this.phases = const [],
    this.pauses = const [],
    this.height = 180,
    super.key,
  });

  final List<int> heartRateBpm;
  final int sampleIntervalSeconds;
  final CardioTargetZone? zone;
  final List<CardioPhase> phases;
  final List<CardioPause> pauses;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final total = Duration(
      seconds: math.max(0, heartRateBpm.length - 1) * sampleIntervalSeconds,
    );
    final labelStyle = GainerTypography.caption.copyWith(
      color: colors.secondaryText,
    );
    return Semantics(
      label: cardioHeartRateChartLabel(
        heartRateBpm,
        total,
        zone,
        pauses: pauses,
        sampleIntervalSeconds: sampleIntervalSeconds,
      ),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: height,
            child: CustomPaint(
              painter: CardioChartPainter(
                heartRateBpm: heartRateBpm,
                zone: zone,
                phases: phases,
                pauses: pauses,
                sampleIntervalSeconds: sampleIntervalSeconds,
                lineColor: colors.primaryText,
                gridColor: colors.separator,
                labelColor: colors.secondaryText,
                labelStyle: labelStyle,
              ),
            ),
          ),
          const SizedBox(height: GainerSpacing.xxs),
          Padding(
            padding: const EdgeInsets.only(left: CardioChartPainter.axisWidth),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('0:00', style: labelStyle),
                Text(formatElapsed(total), style: labelStyle),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Wertebereich der y-Achse in vollen 10 bpm, inklusive Zielbereich.
({int low, int high}) cardioChartRange(
  List<int> heartRateBpm,
  CardioTargetZone? zone, [
  List<CardioPhase> phases = const [],
]) {
  final values = [
    for (final bpm in heartRateBpm)
      if (bpm > 0) bpm,
    ?zone?.lowBpm,
    ?zone?.highBpm,
    for (final phase in phases) ...[?phase.lowBpm, ?phase.highBpm],
  ];
  if (values.isEmpty) return (low: 60, high: 180);
  var low = (values.reduce(math.min) - 5) ~/ 10 * 10;
  var high = ((values.reduce(math.max) + 5) / 10).ceil() * 10;
  if (high - low < 20) high = low + 20;
  low = math.max(0, low);
  return (low: low, high: high);
}

class CardioChartPainter extends CustomPainter {
  const CardioChartPainter({
    required this.heartRateBpm,
    required this.zone,
    this.phases = const [],
    this.pauses = const [],
    this.sampleIntervalSeconds = 5,
    required this.lineColor,
    required this.gridColor,
    required this.labelColor,
    required this.labelStyle,
  });

  /// Breite der y-Achsenbeschriftung links.
  static const axisWidth = 34.0;

  final List<int> heartRateBpm;
  final CardioTargetZone? zone;
  final List<CardioPhase> phases;
  final List<CardioPause> pauses;
  final int sampleIntervalSeconds;
  final Color lineColor;
  final Color gridColor;
  final Color labelColor;
  final TextStyle labelStyle;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    const top = 6.0;
    final plot = Rect.fromLTRB(axisWidth, top, size.width, size.height - top);
    final range = cardioChartRange(heartRateBpm, zone, phases);
    double yOf(num bpm) =>
        plot.bottom -
        plot.height * (bpm - range.low) / (range.high - range.low);

    _paintPauses(canvas, plot);
    _paintBands(canvas, plot, yOf);
    _paintGrid(canvas, plot, range, yOf);
    if (heartRateBpm.isEmpty) return;
    _paintLine(canvas, plot, yOf);
  }

  int get _totalSeconds =>
      math.max(1, (heartRateBpm.length - 1) * sampleIntervalSeconds);

  /// Graue Fläche über die volle Höhe je Pause.
  void _paintPauses(Canvas canvas, Rect plot) {
    if (pauses.isEmpty) return;
    final paint = Paint()..color = gridColor.withValues(alpha: .35);
    final total = _totalSeconds;
    for (final pause in pauses) {
      if (pause.startOffsetSeconds >= total) continue;
      final end = math.min(pause.endOffsetSeconds, total);
      canvas.drawRect(
        Rect.fromLTRB(
          plot.left + plot.width * pause.startOffsetSeconds / total,
          plot.top,
          plot.left + plot.width * end / total,
          plot.bottom,
        ),
        paint,
      );
    }
  }

  void _paintBands(Canvas canvas, Rect plot, double Function(num) yOf) {
    final bandPaint = Paint()..color = lineColor.withValues(alpha: .16);
    // Die Fläche allein hebt sich kaum ab (1,3:1); gestrichelte Kanten in
    // der Linienfarbe zeigen den Zielbereich (WCAG 1.4.11) und bleiben von
    // der durchgezogenen Pulskurve unterscheidbar.
    final edgePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 1;
    void band(Rect rect) {
      canvas.drawRect(rect, bandPaint);
      for (final y in [rect.top, rect.bottom]) {
        for (var x = rect.left; x < rect.right; x += 6) {
          canvas.drawLine(
            Offset(x, y),
            Offset(math.min(x + 3, rect.right), y),
            edgePaint,
          );
        }
      }
    }

    if (phases.isNotEmpty) {
      // Stufen: je Phase ein Band über deren Zeitraum, am Ende der Kurve
      // abgeschnitten. Phasen gelten in aktiver Zeit; Pausen verschieben sie.
      final totalSeconds = _totalSeconds;
      for (final phase in phases) {
        final phaseZone = phase.zone;
        final start = CardioPause.wallSecond(pauses, phase.startOffsetSeconds);
        if (phaseZone == null || start >= totalSeconds) continue;
        final end = math.min(
          CardioPause.wallSecond(
            pauses,
            phase.endOffsetSeconds,
            inclusive: false,
          ),
          totalSeconds,
        );
        band(
          Rect.fromLTRB(
            plot.left + plot.width * start / totalSeconds,
            yOf(phaseZone.highBpm),
            plot.left + plot.width * end / totalSeconds,
            yOf(phaseZone.lowBpm),
          ),
        );
      }
    }
    final zoneBand = phases.isEmpty ? zone : null;
    if (zoneBand != null) {
      band(
        Rect.fromLTRB(
          plot.left,
          yOf(zoneBand.highBpm),
          plot.right,
          yOf(zoneBand.lowBpm),
        ),
      );
    }
  }

  void _paintGrid(
    Canvas canvas,
    Rect plot,
    ({int low, int high}) range,
    double Function(num) yOf,
  ) {
    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = 0.5;
    final middle = (range.low + range.high) ~/ 2;
    for (final value in {range.low, middle, range.high}) {
      final y = yOf(value);
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), grid);
      final label = TextPainter(
        text: TextSpan(text: '$value', style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(
        canvas,
        Offset(axisWidth - label.width - 6, y - label.height / 2),
      );
    }
  }

  void _paintLine(Canvas canvas, Rect plot, double Function(num) yOf) {
    final count = heartRateBpm.length;
    double xOf(int index) => count == 1
        ? plot.center.dx
        : plot.left + plot.width * index / (count - 1);
    Offset pointOf(int index) => Offset(xOf(index), yOf(heartRateBpm[index]));
    final line = Paint()
      ..color = lineColor
      ..strokeWidth = CardioLinePainter.strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final dot = Paint()..color = lineColor;
    void square(int index, double side) => canvas.drawRect(
      Rect.fromCenter(center: pointOf(index), width: side, height: side),
      dot,
    );
    canvas.save();
    canvas.clipRect(plot.inflate(4));
    for (final segment in _segments()) {
      if (segment.indices.length == 1) {
        // Ein einzelner Wert zwischen Lücken: kleines Quadrat statt Linie.
        square(segment.indices.single, CardioLinePainter.lonePointSide);
        continue;
      }
      final first = pointOf(segment.indices.first);
      final path = Path()..moveTo(first.dx, first.dy);
      for (final index in segment.indices.skip(1)) {
        final point = pointOf(index);
        path.lineTo(point.dx, point.dy);
      }
      canvas.drawPath(segment.paused ? _dashed(path) : path, line);
    }
    // Der letzte Wert als 6 × 6-Quadrat (Spec 3.4).
    final last = heartRateBpm.lastIndexWhere((bpm) => bpm > 0);
    if (last >= 0) square(last, CardioLinePainter.lastPointSide);
    canvas.restore();
  }

  /// Zusammenhängende Stücke der Kurve: Werte ohne Signal (0) trennen sie,
  /// ebenso ein Wechsel in eine Pause oder aus ihr. Beim Wechsel endet das
  /// alte Stück am ersten Wert des neuen, damit die Linie durchgeht.
  List<({bool paused, List<int> indices})> _segments() {
    final segments = <({bool paused, List<int> indices})>[];
    List<int>? current;
    var currentPaused = false;
    for (var i = 0; i < heartRateBpm.length; i++) {
      if (heartRateBpm[i] <= 0) {
        current = null;
        continue;
      }
      final paused = CardioPause.isPaused(pauses, i * sampleIntervalSeconds);
      if (current != null && paused != currentPaused) {
        current.add(i);
        current = null;
      }
      if (current == null) {
        current = [];
        currentPaused = paused;
        segments.add((paused: paused, indices: current));
      }
      current.add(i);
    }
    return segments;
  }

  /// Gestrichelte Fassung von [source] für den Puls in Pausen.
  static Path _dashed(Path source) {
    const dash = 4.0;
    const gap = 4.0;
    final result = Path();
    for (final metric in source.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += dash + gap) {
        result.addPath(
          metric.extractPath(d, math.min(d + dash, metric.length)),
          Offset.zero,
        );
      }
    }
    return result;
  }

  @override
  bool shouldRepaint(covariant CardioChartPainter old) =>
      old.heartRateBpm != heartRateBpm ||
      old.zone != zone ||
      old.phases != phases ||
      old.pauses != pauses ||
      old.lineColor != lineColor ||
      old.gridColor != gridColor ||
      old.labelColor != labelColor;
}

/// Textalternative zur Pulskurve: Dauer, Spanne, Durchschnitt und Ziel statt
/// „Pulskurve“ ohne Werte.
String cardioHeartRateChartLabel(
  List<int> heartRateBpm,
  Duration total,
  CardioTargetZone? zone, {
  List<CardioPause> pauses = const [],
  int sampleIntervalSeconds = 5,
}) {
  // Wie die Kennzahlen ohne Werte aus Pausen.
  final valid = [
    for (var i = 0; i < heartRateBpm.length; i++)
      if (heartRateBpm[i] > 0 &&
          !CardioPause.isPaused(pauses, i * sampleIntervalSeconds))
        heartRateBpm[i],
  ];
  final parts = ['Pulskurve über ${formatElapsed(total)}'];
  if (pauses.isNotEmpty) {
    parts.add(pauses.length == 1 ? '1 Pause' : '${pauses.length} Pausen');
  }
  if (valid.isNotEmpty) {
    final low = valid.reduce(math.min);
    final high = valid.reduce(math.max);
    final average = valid.reduce((a, b) => a + b) / valid.length;
    parts.add('Puls zwischen $low und ${formatBpm(high)}');
    parts.add('Durchschnitt ${formatAverageBpm(average)}');
  }
  if (zone != null) parts.add('Zielbereich $zone bpm');
  return '${parts.join(', ')}.';
}
