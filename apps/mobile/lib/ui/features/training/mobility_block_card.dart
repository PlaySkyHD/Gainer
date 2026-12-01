import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../domain/models/training/workout_model.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'mobility_picker_sheet.dart';
import 'mobility_timer_sheet.dart';
import 'training_format.dart';
import 'workout_view_model.dart';

/// Ob der Block „Dehnen & Mobilität“ im Training erscheint: im aktiven
/// Training, sobald es einen Katalog gibt, sonst nur mit Einträgen.
bool showsMobilityBlock(WorkoutViewModel viewModel, Workout workout) =>
    workout.mobilityEntries.isNotEmpty ||
    (workout.isActive && viewModel.mobilityCatalog != null);

/// Karte „Dehnen & Mobilität“ unter den Übungsblöcken: Einträge mit Dauer,
/// Stepper (±15 s), „je Seite“, Wischen zum Löschen und Timer im aktiven
/// Training; darunter „Übung hinzufügen“.
class MobilityBlockCard extends StatelessWidget {
  const MobilityBlockCard({
    required this.viewModel,
    required this.workout,
    super.key,
  });

  final WorkoutViewModel viewModel;
  final Workout workout;

  Future<void> _add(BuildContext context) async {
    final provider = viewModel.mobilityCatalog;
    if (provider == null) return;
    final picked = await showMobilityPicker(context, provider: provider);
    if (picked == null || !context.mounted) return;
    final added = await viewModel.addMobilityExercise(picked);
    if (added && context.mounted) {
      unawaited(
        showGainerConfirmation(
          context,
          '${picked.name} hinzugefügt',
          showHud: false,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final entries = workout.mobilityEntries;
    final full = entries.length >= MobilityEntry.maxEntriesPerWorkout;
    final footer = [
      if (entries.isNotEmpty) 'Gesamt ${formatMobilityTotal(entries)}',
      if (full)
        'Höchstens ${MobilityEntry.maxEntriesPerWorkout} Übungen je Training.',
    ];
    return GainerGroupedSection(
      key: const ValueKey('mobility-block'),
      header: mobilityBlockTitle,
      footer: footer.isEmpty ? null : footer.join(' · '),
      children: [
        for (final entry in entries)
          _MobilityEntryRow(
            key: ValueKey('mobility-entry-${entry.mobilityEntryId}'),
            entry: entry,
            name: viewModel.mobilityNameFor(entry),
            showTimer: workout.isActive,
            onStep: (delta) =>
                viewModel.stepMobilityDuration(entry.mobilityEntryId, delta),
            onRemove: () =>
                unawaited(viewModel.removeMobilityEntry(entry.mobilityEntryId)),
          ),
        if (viewModel.mobilityCatalog != null)
          GainerListRow(
            key: const ValueKey('mobility-add'),
            title: 'Übung hinzufügen',
            leadingIcon: CupertinoIcons.add,
            enabled: viewModel.canAddMobilityEntry,
            onTap: () => _add(context),
          ),
      ],
    );
  }
}

class _MobilityEntryRow extends StatelessWidget {
  const _MobilityEntryRow({
    required this.entry,
    required this.name,
    required this.showTimer,
    required this.onStep,
    required this.onRemove,
    super.key,
  });

  final MobilityEntry entry;
  final String name;
  final bool showTimer;
  final ValueChanged<int> onStep;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final id = entry.mobilityEntryId;
    final duration = formatMobilityEntryDuration(entry);
    return GainerSwipeToDelete(
      dismissKey: ValueKey('mobility-dismiss-$id'),
      label: 'Entfernen',
      confirm: () async => true,
      onDeleted: onRemove,
      child: ColoredBox(
        color: colors.surface,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            GainerSpacing.m,
            GainerSpacing.xs,
            GainerSpacing.xs,
            GainerSpacing.xs,
          ),
          // Name und Stepper stehen immer untereinander, so passt beides auch
          // bei großer Schrift ohne eigene Stapel-Schwelle.
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      name,
                      style: GainerTypography.body.copyWith(
                        color: colors.primaryText,
                      ),
                    ),
                  ),
                  if (showTimer)
                    GainerToolbarButton(
                      key: ValueKey('mobility-timer-$id'),
                      icon: CupertinoIcons.timer,
                      semanticLabel: 'Timer für $name starten',
                      onPressed: () => showMobilityTimerSheet(
                        context,
                        name: name,
                        entry: entry,
                      ),
                    ),
                ],
              ),
              Row(
                children: [
                  _StepButton(
                    key: ValueKey('mobility-minus-$id'),
                    icon: CupertinoIcons.minus_circle,
                    semanticLabel: '$name: 15 Sekunden weniger',
                    onPressed:
                        entry.durationSeconds > MobilityEntry.minDurationSeconds
                        ? () => onStep(-mobilityDurationStepSeconds)
                        : null,
                  ),
                  Flexible(
                    child: Semantics(
                      label: 'Dauer $duration',
                      excludeSemantics: true,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: GainerSpacing.xs,
                        ),
                        child: Text(
                          duration,
                          key: ValueKey('mobility-duration-$id'),
                          textAlign: TextAlign.center,
                          style: GainerTypography.value.copyWith(
                            color: colors.primaryText,
                          ),
                        ),
                      ),
                    ),
                  ),
                  _StepButton(
                    key: ValueKey('mobility-plus-$id'),
                    icon: CupertinoIcons.plus_circle,
                    semanticLabel: '$name: 15 Sekunden mehr',
                    onPressed:
                        entry.durationSeconds < MobilityEntry.maxDurationSeconds
                        ? () => onStep(mobilityDurationStepSeconds)
                        : null,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
    super.key,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: const Size.square(GainerRadii.iconButtonDiameter),
      onPressed: onPressed,
      child: Icon(
        icon,
        size: 28,
        color: onPressed == null ? colors.placeholderText : colors.accent,
        semanticLabel: semanticLabel,
      ),
    );
  }
}
