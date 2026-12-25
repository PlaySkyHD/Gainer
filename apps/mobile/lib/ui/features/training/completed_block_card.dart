import 'package:flutter/cupertino.dart';

import '../../../domain/models/training/timed_sets.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'training_window_keys.dart';

/// Erledigte Übung im laufenden Training, zu einer Panel-Zeile
/// zusammengeklappt (Spec 9.3, Punkt 4): Konturquadrat mit Häkchen in
/// Textfarbe (kein Signal), Name in `headline`, darunter Werte und
/// Satzzahl in `meta` („95 kg × 8, 7, 8 · 3/3 Sätze“), rechts ⌄. Antippen
/// klappt sie wieder auf. So steht die nächste offene Übung weiter oben, und
/// der Blick zwischen zwei Sätzen findet sie ohne Suchen.
class CompletedBlockCard extends StatelessWidget {
  const CompletedBlockCard({
    required this.block,
    required this.unit,
    required this.onExpand,
    this.supersetLabel,
    super.key,
  });

  final WorkoutBlock block;
  final WeightUnit unit;
  final VoidCallback onExpand;

  /// Buchstabe im Superset (A, B, …), wie auf der offenen Karte.
  final String? supersetLabel;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final count = block.sets.length;
    final sets = count == 1 ? '1/1 Satz' : '$count/$count Sätze';
    final values = completedBlockValues(block, unit);
    final detail = [if (values.isNotEmpty) values, sets].join(' · ');
    return GainerCard(
      padding: EdgeInsets.zero,
      clip: true,
      child: GainerPressable(
        key: ValueKey('workout-block-collapsed-${block.workoutExerciseId}'),
        onTap: onExpand,
        semanticLabel: [
          block.exerciseNameSnapshot,
          'erledigt',
          '$count von $count ${count == 1 ? 'Satz' : 'Sätzen'}',
          if (values.isNotEmpty) values,
        ].join(', '),
        semanticHint: 'Aufklappen',
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: GainerSpacing.m,
            vertical: GainerSpacing.s,
          ),
          child: Row(
            children: [
              const TrainingDoneSquare(),
              const SizedBox(width: GainerSpacing.s),
              if (supersetLabel case final letter?) ...[
                Text(
                  letter,
                  style: GainerTypography.label.copyWith(
                    color: colors.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: GainerSpacing.xs),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      block.exerciseNameSnapshot,
                      style: GainerTypography.headline.copyWith(
                        color: colors.primaryText,
                      ),
                    ),
                    Text(
                      detail,
                      style: GainerTypography.meta.copyWith(
                        color: colors.secondaryText,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: GainerSpacing.xs),
              Icon(
                CupertinoIcons.chevron_down,
                size: GainerDesign.glyph(context, 15),
                color: colors.control,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Erfasste Werte einer Übung kurz, so wie sie in den Feldern stehen:
/// aufeinanderfolgende Sätze mit gleichem Gewicht zusammen, etwa
/// „95 kg × 8, 8, 7“ oder „60 kg × 10 · 80 kg × 8, 6“. Ohne Gewichtsspalte
/// nur die Wiederholungen („12, 10 Wdh.“), Zusatzlast mit „+“,
/// Unterstützung mit „Unterst.“. Auf Zeit oder Strecke „1:30 min, 45 s“ oder
/// „32 kg · 40 m, 30 m“.
String completedBlockValues(WorkoutBlock block, WeightUnit unit) {
  final kind = block.exerciseTypeSnapshot;
  if (!kind.hasRepetitions) return _timedBlockValues(block, unit);
  final groups = <(double?, List<int>)>[];
  for (final set in block.sets) {
    final repetitions = set.repetitions;
    if (repetitions == null) continue;
    final weight = kind.hasWeight ? set.weightKg : null;
    if (groups.isNotEmpty && groups.last.$1 == weight) {
      groups.last.$2.add(repetitions);
    } else {
      groups.add((weight, [repetitions]));
    }
  }
  return [
    for (final (weight, repetitions) in groups)
      _repetitionGroup(weight, repetitions, kind, unit),
  ].join(' · ');
}

String _repetitionGroup(
  double? weight,
  List<int> repetitions,
  ExerciseKind kind,
  WeightUnit unit,
) => weight == null || (weight == 0 && kind != ExerciseKind.strength)
    ? '${repetitions.join(', ')} Wdh.'
    : '${_weightPrefix(kind)}${formatWeight(weight, unit)} ${unit.label} '
          '× ${repetitions.join(', ')}';

String _timedBlockValues(WorkoutBlock block, WeightUnit unit) {
  final kind = block.exerciseTypeSnapshot;
  final groups = <(double?, List<String>)>[];
  for (final set in block.sets) {
    final values = timedSetText(set.copyWith(weightKg: () => null), kind, unit);
    if (values == null) continue;
    final weight = set.weightKg == 0 ? null : set.weightKg;
    if (groups.isNotEmpty && groups.last.$1 == weight) {
      groups.last.$2.add(values);
    } else {
      groups.add((weight, [values]));
    }
  }
  return [
    for (final (weight, values) in groups)
      [
        ?timedSetText(LoggedSet(setId: '', weightKg: weight), kind, unit),
        values.join(', '),
      ].join(' · '),
  ].join('; ');
}

String _weightPrefix(ExerciseKind kind) => switch (kind) {
  ExerciseKind.bodyweightLoaded => '+',
  ExerciseKind.assisted => 'Unterst. ',
  _ => '',
};
