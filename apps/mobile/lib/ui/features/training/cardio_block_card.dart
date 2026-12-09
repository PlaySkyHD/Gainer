import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../domain/models/training/cardio_block.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'cardio_block_sheet.dart';
import 'workout_view_model.dart';

/// Karte „Cardio vorher“ über den Übungen oder „Cardio danach“ darunter, mit
/// den Cardio-Blöcken des Trainings dieser Lage. Ohne Blöcke dieser Lage
/// erscheint sie nicht. Ein Tipp hakt einen Block ab oder öffnet ihn wieder;
/// eine passende Cardio-Einheit am selben Tag hakt ihn fest ab.
class CardioBlockCard extends StatelessWidget {
  const CardioBlockCard({
    required this.viewModel,
    required this.workout,
    required this.placement,
    super.key,
  });

  final WorkoutViewModel viewModel;
  final Workout workout;
  final CardioBlockPlacement placement;

  /// Ob die Karte für [placement] etwas zu zeigen hat.
  static bool showsFor(Workout workout, CardioBlockPlacement placement) =>
      workout.cardioBlocks.any((block) => block.placement == placement);

  @override
  Widget build(BuildContext context) {
    final blocks = [
      for (final block in workout.cardioBlocks)
        if (block.placement == placement) block,
    ];
    return GainerGroupedSection(
      key: ValueKey('cardio-blocks-${placement.wireName}'),
      header: switch (placement) {
        CardioBlockPlacement.before => 'Cardio vorher',
        CardioBlockPlacement.after => 'Cardio danach',
      },
      children: [
        for (final block in blocks)
          _CardioBlockRow(
            key: ValueKey('cardio-block-${block.cardioBlockId}'),
            block: block,
            doneBy: viewModel.cardioDoneBy(block),
            onToggle: () =>
                unawaited(viewModel.toggleCardioBlock(block.cardioBlockId)),
          ),
      ],
    );
  }
}

class _CardioBlockRow extends StatelessWidget {
  const _CardioBlockRow({
    required this.block,
    required this.doneBy,
    required this.onToggle,
    super.key,
  });

  final WorkoutCardioBlock block;
  final CardioBlockDoneBy? doneBy;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final done = doneBy != null;
    final bySession = doneBy == CardioBlockDoneBy.cardioSession;
    final subtitle = [
      block.kind.label,
      ?block.intensity,
      if (bySession) 'Cardio-Einheit erfasst',
    ].join(' · ');
    return Semantics(
      checked: done,
      child: GainerListRow(
        title: cardioBlockTitle(
          activityType: block.activityType,
          targetMinutes: block.targetMinutes,
        ),
        subtitle: subtitle,
        // Von einer Einheit erledigt: Der Haken lässt sich nicht öffnen.
        onTap: bySession ? null : onToggle,
        trailing: Icon(
          done ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.circle,
          key: ValueKey('cardio-block-tick-${block.cardioBlockId}'),
          size: GainerDesign.glyph(context, 26),
          color: done ? colors.accent : colors.secondaryText,
          semanticLabel: done ? 'Erledigt' : 'Offen',
        ),
      ),
    );
  }
}
