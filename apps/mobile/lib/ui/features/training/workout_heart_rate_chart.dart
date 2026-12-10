import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../../../domain/models/training/workout_heart_rate.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../core/theme.dart';
import '../cardio/cardio_heart_rate_chart.dart';
import 'training_format.dart';

/// Satzmarken und Übungsbalken eines Trainings in Sekunden ab dem Start.
typedef WorkoutChartMarks = ({
  List<int> setSeconds,
  List<({int startSeconds, int endSeconds})> exerciseSpans,
});

/// Je abgehaktem Satz ein Strich, je Übung ein Balken vom ersten bis zum
/// letzten abgehakten Satz; Zeiten vor dem Start fallen weg.
WorkoutChartMarks workoutChartMarks(Workout workout) {
  final start = workout.startedAtUtc.toUtc();
  int? secondsOf(LoggedSet set) {
    final at = set.completedAtUtc;
    if (at == null) return null;
    final seconds = at.toUtc().difference(start).inSeconds;
    return seconds < 0 ? null : seconds;
  }

  final marks = <int>[];
  final spans = <({int startSeconds, int endSeconds})>[];
  for (final block in workout.exercises) {
    final own = [for (final set in block.sets) ?secondsOf(set)]..sort();
    marks.addAll(own);
    if (own.isNotEmpty) {
      spans.add((startSeconds: own.first, endSeconds: own.last));
    }
  }
  return (setSeconds: marks..sort(), exerciseSpans: spans);
}

/// Pulskurve eines beendeten Krafttrainings (#804): die Cardio-Kurve ohne
/// Zielbereich, darüber ein dünner Strich je abgehaktem Satz und darunter je
/// Übung ein Balken. VoiceOver liest nur die Zusammenfassung der Kurve.
class WorkoutHeartRateChart extends StatelessWidget {
  const WorkoutHeartRateChart({
    required this.heartRate,
    required this.marks,
    this.height = 180,
    super.key,
  });

  final WorkoutHeartRate heartRate;
  final WorkoutChartMarks marks;
  final double height;

  static const _barHeight = 4.0;
  static const _barGap = 2.0;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final values = heartRate.heartRateBpm;
    final interval = heartRate.sampleIntervalSeconds;
    final total = Duration(seconds: math.max(0, values.length - 1) * interval);
    final labelStyle = GainerTypography.caption.copyWith(
      color: colors.secondaryText,
    );
    final lanes = _lanes(marks.exerciseSpans);
    final laneCount = lanes.isEmpty ? 0 : lanes.reduce(math.max) + 1;
    return Semantics(
      label: cardioHeartRateChartLabel(
        values,
        total,
        null,
        sampleIntervalSeconds: interval,
      ),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            key: const ValueKey('workout-heart-rate-chart'),
            height: height,
            child: CustomPaint(
              painter: CardioChartPainter(
                heartRateBpm: values,
                zone: null,
                sampleIntervalSeconds: interval,
                lineColor: colors.primaryText,
                gridColor: colors.separator,
                labelColor: colors.secondaryText,
                labelStyle: labelStyle,
              ),
              foregroundPainter: _SetMarksPainter(
                setSeconds: marks.setSeconds,
                totalSeconds: total.inSeconds,
                color: colors.secondaryText,
              ),
            ),
          ),
          if (laneCount > 0) ...[
            const SizedBox(height: GainerSpacing.xxs),
            SizedBox(
              key: const ValueKey('workout-heart-rate-exercise-bars'),
              height: laneCount * (_barHeight + _barGap),
              child: CustomPaint(
                painter: _ExerciseBarsPainter(
                  spans: marks.exerciseSpans,
                  lanes: lanes,
                  totalSeconds: total.inSeconds,
                  color: colors.accent,
                ),
              ),
            ),
          ],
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

  /// Zeile je Balken: Übungen, die sich zeitlich überschneiden (Supersätze),
  /// liegen untereinander.
  static List<int> _lanes(List<({int startSeconds, int endSeconds})> spans) {
    final laneEnds = <int>[];
    final lanes = <int>[];
    for (final span in spans) {
      var lane = laneEnds.indexWhere((end) => end < span.startSeconds);
      if (lane < 0) {
        lane = laneEnds.length;
        laneEnds.add(span.endSeconds);
      } else {
        laneEnds[lane] = span.endSeconds;
      }
      lanes.add(lane);
    }
    return lanes;
  }

  /// x-Position einer Sekunde im Diagramm, wie die Kurve gerechnet.
  static double xOf(int seconds, int totalSeconds, double left, double width) =>
      left +
      width * math.min(seconds, totalSeconds) / math.max(1, totalSeconds);
}

/// Senkrechter Strich je Satzzeit über die Höhe der Kurve.
class _SetMarksPainter extends CustomPainter {
  const _SetMarksPainter({
    required this.setSeconds,
    required this.totalSeconds,
    required this.color,
  });

  final List<int> setSeconds;
  final int totalSeconds;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || totalSeconds <= 0) return;
    // Gleiche Fläche wie die Kurve in [CardioChartPainter].
    const top = 6.0;
    const left = CardioChartPainter.axisWidth;
    final width = size.width - left;
    final paint = Paint()
      ..color = color.withValues(alpha: .6)
      ..strokeWidth = 1;
    for (final seconds in setSeconds) {
      final x = WorkoutHeartRateChart.xOf(seconds, totalSeconds, left, width);
      canvas.drawLine(Offset(x, top), Offset(x, size.height - top), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SetMarksPainter old) =>
      old.setSeconds != setSeconds ||
      old.totalSeconds != totalSeconds ||
      old.color != color;
}

/// Je Übung ein Balken unter der Kurve; benachbarte Übungen wechseln die
/// Deckkraft, damit sie sich abheben.
class _ExerciseBarsPainter extends CustomPainter {
  const _ExerciseBarsPainter({
    required this.spans,
    required this.lanes,
    required this.totalSeconds,
    required this.color,
  });

  final List<({int startSeconds, int endSeconds})> spans;
  final List<int> lanes;
  final int totalSeconds;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || totalSeconds <= 0) return;
    const left = CardioChartPainter.axisWidth;
    final width = size.width - left;
    for (var i = 0; i < spans.length; i++) {
      final span = spans[i];
      final x0 = WorkoutHeartRateChart.xOf(
        span.startSeconds,
        totalSeconds,
        left,
        width,
      );
      final x1 = math.max(
        x0 + WorkoutHeartRateChart._barHeight,
        WorkoutHeartRateChart.xOf(span.endSeconds, totalSeconds, left, width),
      );
      final y =
          lanes[i] *
          (WorkoutHeartRateChart._barHeight + WorkoutHeartRateChart._barGap);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            x0,
            y,
            math.min(x1, size.width) - x0,
            WorkoutHeartRateChart._barHeight,
          ),
          const Radius.circular(2),
        ),
        Paint()..color = color.withValues(alpha: i.isEven ? 1 : .5),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ExerciseBarsPainter old) =>
      old.spans != spans ||
      old.lanes != lanes ||
      old.totalSeconds != totalSeconds ||
      old.color != color;
}
