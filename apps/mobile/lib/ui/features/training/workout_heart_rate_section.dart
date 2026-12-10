import 'package:flutter/cupertino.dart';

import '../../../domain/models/training/workout_heart_rate_analysis.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import '../cardio/cardio_format.dart';
import 'set_row.dart';
import 'workout_heart_rate_chart.dart';
import 'workout_heart_rate_format.dart';

/// Abschnitt „Puls“ eines beendeten Krafttrainings (#804): Kurve mit
/// Satzmarken und Übungsbalken, Ø-Puls, Max-Puls, Ø-Erholung und die Quelle.
/// Ohne Pulsreihe zeigt die Ansicht ihn nicht.
class WorkoutHeartRateSection extends StatelessWidget {
  const WorkoutHeartRateSection({
    required this.workout,
    required this.analysis,
    super.key,
  });

  final Workout workout;
  final WorkoutHeartRateAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    final heartRate = workout.heartRate!;
    final average = analysis.averageBpm;
    final max = analysis.maxBpm;
    final recovery = analysis.averageRecovery60Bpm;
    return GainerGroupedSection(
      key: const ValueKey('workout-heart-rate-section'),
      header: 'Puls',
      footer: heartRateSourceText(heartRate),
      children: [
        Padding(
          padding: const EdgeInsets.all(GainerSpacing.m),
          child: WorkoutHeartRateChart(
            heartRate: heartRate,
            marks: workoutChartMarks(workout),
          ),
        ),
        GainerListRow(
          title: 'Ø-Puls',
          value: average == null ? '–' : formatBpm(average),
        ),
        GainerListRow(
          title: 'Max-Puls',
          value: max == null ? '–' : formatBpm(max),
        ),
        GainerListRow(
          title: 'Ø-Erholung',
          value: recovery == null
              ? '–'
              : '${formatBpmChange(-recovery)} in 1 min',
        ),
      ],
    );
  }
}

/// Kurzzeile unter dem Übungsnamen; nichts ohne Wert.
class ExerciseHeartRateLine extends StatelessWidget {
  const ExerciseHeartRateLine({required this.value, super.key});

  final ExerciseHeartRate value;

  @override
  Widget build(BuildContext context) {
    final text = exerciseHeartRateText(value);
    if (text == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: GainerSpacing.xxs),
      // Eigener Fokus für VoiceOver, nicht in der Karte aufgelöst.
      child: Semantics(
        container: true,
        label: exerciseHeartRateLabel(value),
        excludeSemantics: true,
        child: Text(
          text,
          key: ValueKey('exercise-heart-rate-${value.workoutExerciseId}'),
          style: GainerTypography.label.copyWith(
            color: GainerDesign.colorsOf(context).secondaryText,
          ),
        ),
      ),
    );
  }
}

/// Pulsangabe eines Satzes in eigener Zeile unter Gewicht × Wiederholungen,
/// auf der Flucht der Werte; nichts ohne Wert.
class SetHeartRateLine extends StatelessWidget {
  const SetHeartRateLine({required this.value, super.key});

  final SetHeartRate value;

  @override
  Widget build(BuildContext context) {
    final text = setHeartRateText(value);
    if (text == null) return const SizedBox.shrink();
    final style = GainerTypography.label.copyWith(
      color: GainerDesign.colorsOf(context).secondaryText,
    );
    return Padding(
      padding: const EdgeInsets.only(
        left: SetGrid.sideWidth + SetGrid.gap,
        top: GainerSpacing.xxs,
      ),
      child: Semantics(
        container: true,
        label: setHeartRateLabel(value),
        excludeSemantics: true,
        child: Text.rich(
          key: ValueKey('set-heart-rate-${value.setId}'),
          TextSpan(
            children: [
              // Herz wie im Live-Puls des Trainingskopfs; die App-Schrift
              // hat kein „♥“.
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Icon(
                  CupertinoIcons.heart_fill,
                  size: style.fontSize! * 0.8,
                  color: style.color,
                ),
              ),
              TextSpan(text: ' $text'),
            ],
          ),
          style: style,
        ),
      ),
    );
  }
}
