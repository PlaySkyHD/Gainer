import 'package:flutter/cupertino.dart';

import '../../../domain/models/training/workout_input.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';

/// Erledigte Übung im laufenden Training, zu einer Zeile zusammengeklappt:
/// Haken, Name, „3/3 Sätze“ und die erfassten Werte kurz. Antippen klappt
/// sie wieder auf. So steht die nächste offene Übung weiter oben, und der
/// Blick zwischen zwei Sätzen findet sie ohne Suchen.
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
    // Bei großer Schrift rückt die Satzzahl unter den Namen; daneben würde
    // der Name mitten im Wort umbrechen.
    final stacked = MediaQuery.textScalerOf(context).scale(1) >= 1.3;
    final detail = stacked
        ? [sets, if (values.isNotEmpty) values].join(' · ')
        : values;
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
              Icon(
                CupertinoIcons.checkmark_circle_fill,
                size: 22,
                color: colors.accent,
              ),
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
                      style: GainerTypography.body.copyWith(
                        color: colors.primaryText,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (detail.isNotEmpty)
                      Text(
                        detail,
                        style: GainerTypography.label.copyWith(
                          color: colors.secondaryText,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: GainerSpacing.xs),
              if (!stacked) ...[
                Text(
                  sets,
                  style: GainerTypography.label.copyWith(
                    color: colors.secondaryText,
                  ),
                ),
                const SizedBox(width: GainerSpacing.xxs),
              ],
              Icon(
                CupertinoIcons.chevron_down,
                size: 14,
                color: colors.secondaryText,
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
/// Unterstützung mit „Unterst.“.
String completedBlockValues(WorkoutBlock block, WeightUnit unit) {
  final kind = block.exerciseTypeSnapshot;
  final groups = <(double?, List<int>)>[];
  for (final set in block.sets) {
    final repetitions = set.repetitions;
    if (repetitions == null) continue;
    final weight = kind == ExerciseKind.bodyweightOnly ? null : set.weightKg;
    if (groups.isNotEmpty && groups.last.$1 == weight) {
      groups.last.$2.add(repetitions);
    } else {
      groups.add((weight, [repetitions]));
    }
  }
  return [
    for (final (weight, repetitions) in groups)
      if (weight == null || (weight == 0 && kind != ExerciseKind.strength))
        '${repetitions.join(', ')} Wdh.'
      else
        '${_weightPrefix(kind)}${formatWeight(weight, unit)} ${unit.label} '
            '× ${repetitions.join(', ')}',
  ].join(' · ');
}

String _weightPrefix(ExerciseKind kind) => switch (kind) {
  ExerciseKind.bodyweightLoaded => '+',
  ExerciseKind.assisted => 'Unterst. ',
  _ => '',
};
