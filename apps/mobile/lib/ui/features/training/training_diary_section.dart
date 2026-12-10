import 'package:flutter/cupertino.dart';

import '../../../domain/models/cardio/cardio_analysis.dart';
import '../../../domain/models/cardio/cardio_session.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../core/components/components.dart';
import '../../core/german_date_time.dart';
import '../../core/theme.dart';
import '../cardio/cardio_format.dart';
import 'repeat_workout_sheet.dart';
import 'save_workout_as_plan.dart';
import 'schedule_day_actions.dart';
import 'training_format.dart';
import 'training_home_view_model.dart';
import 'training_today_card.dart';

const _deleteLabel = 'Löschen';

enum _DiaryAction { repeat, savePlan, delete }

/// Tagebuch: Trainings nach Monat gruppiert, neueste zuerst.
class TrainingDiarySection extends StatelessWidget {
  const TrainingDiarySection({
    required this.viewModel,
    required this.editing,
    required this.onOpen,
    required this.onStart,
    this.onOpenCardio,
    this.onStartPlan,
    this.onTodayActions,
    this.onSequenceAction,
    super.key,
  });

  final TrainingHomeViewModel viewModel;

  /// Im Bearbeiten-Modus löschen rote Minus-Buttons die Zeilen.
  final bool editing;
  final ValueChanged<Workout> onOpen;
  final VoidCallback onStart;

  /// Öffnet die Detailansicht einer Cardio-Einheit.
  final ValueChanged<CardioSession>? onOpenCardio;

  /// Startet das heute geplante Training wie aus den Plänen. Ohne Wert zeigt
  /// das Tagebuch keine Karte „Heute“.
  final ValueChanged<String>? onStartPlan;

  /// Tagesaktionen (verschieben, auslassen) zur Karte „Heute“.
  final ScheduledTrainingActionsCallback? onTodayActions;

  /// Tagesaktionen der Reihenfolge (überspringen, als Nächstes festlegen).
  final ValueChanged<SequenceAction>? onSequenceAction;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final colors = GainerDesign.colorsOf(context);
        final items = viewModel.items;
        final today = viewModel.openToday;
        final startPlan = onStartPlan;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Wer im Gym den Trainings-Tab öffnet, landet hier: Das offen
            // geplante Training steht oben, statt nur über „+“ ein leeres.
            if (today != null && startPlan != null) ...[
              TrainingTodayCard(
                projection: today,
                onStart: startPlan,
                onSetup: () {},
                onActions: onTodayActions ?? (_, {choice}) {},
                exerciseNamesOf: viewModel.exerciseNamesOf,
                onSequenceAction: onSequenceAction,
              ),
              const SizedBox(height: GainerSpacing.l),
            ],
            if (viewModel.errorMessage case final message?) ...[
              GainerCard(
                child: Text(
                  message,
                  style: GainerTypography.body.copyWith(
                    color: colors.destructive,
                  ),
                ),
              ),
              const SizedBox(height: GainerSpacing.s),
            ],
            if (items.isEmpty && viewModel.isLoading)
              const Center(child: CupertinoActivityIndicator())
            else if (items.isEmpty)
              _EmptyDiary(onStart: onStart)
            else
              for (final month in groupDiaryByMonth(items)) ...[
                GainerSectionHeader(
                  title: formatGermanMonthYear(
                    DateTime(month.year, month.month),
                  ),
                  trailing: formatTrainingCount(month.items.length),
                ),
                const SizedBox(height: GainerSpacing.xs),
                _MonthCard(
                  viewModel: viewModel,
                  items: month.items,
                  editing: editing,
                  onOpen: onOpen,
                  onOpenCardio: onOpenCardio,
                ),
                const SizedBox(height: GainerSpacing.l),
              ],
          ],
        );
      },
    );
  }
}

class _EmptyDiary extends StatelessWidget {
  const _EmptyDiary({required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return GainerCard(
      padding: const EdgeInsets.all(GainerSpacing.l),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Noch keine Trainings',
            textAlign: TextAlign.center,
            style: GainerTypography.cardTitle.copyWith(
              color: colors.primaryText,
            ),
          ),
          const SizedBox(height: GainerSpacing.xs),
          Text(
            'Starte dein erstes Training, dann erscheint es hier im Tagebuch.',
            textAlign: TextAlign.center,
            style: GainerTypography.body.copyWith(color: colors.secondaryText),
          ),
          const SizedBox(height: GainerSpacing.m),
          GainerPillButton(
            key: const ValueKey('training-start-empty'),
            label: 'Training starten',
            onPressed: onStart,
          ),
        ],
      ),
    );
  }
}

class _MonthCard extends StatelessWidget {
  const _MonthCard({
    required this.viewModel,
    required this.items,
    required this.editing,
    required this.onOpen,
    required this.onOpenCardio,
  });

  final TrainingHomeViewModel viewModel;
  final List<DiaryItem> items;
  final bool editing;
  final ValueChanged<Workout> onOpen;
  final ValueChanged<CardioSession>? onOpenCardio;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(GainerRadii.card),
      child: DecoratedBox(
        decoration: BoxDecoration(color: colors.surface),
        child: Column(
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0)
                Container(
                  height: 0.5,
                  margin: const EdgeInsets.only(left: GainerSpacing.m),
                  color: colors.separator,
                ),
              switch (items[i]) {
                WorkoutDiaryItem(:final workout) => _DiaryRow(
                  viewModel: viewModel,
                  workout: workout,
                  editing: editing,
                  onOpen: onOpen,
                ),
                CardioDiaryItem(:final session) => _CardioRow(
                  viewModel: viewModel,
                  session: session,
                  editing: editing,
                  onOpen: onOpenCardio,
                ),
              },
            ],
          ],
        ),
      ),
    );
  }
}

class _DiaryRow extends StatelessWidget {
  const _DiaryRow({
    required this.viewModel,
    required this.workout,
    required this.editing,
    required this.onOpen,
  });

  final TrainingHomeViewModel viewModel;
  final Workout workout;
  final bool editing;
  final ValueChanged<Workout> onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final row = _rowContent(context, colors);
    if (editing) {
      return Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(left: GainerSpacing.s),
            child: GainerDeleteMinusButton(
              semanticLabel: '${workout.title} löschen',
              onPressed: () => _deleteAfterConfirmation(context),
            ),
          ),
          Expanded(child: row),
        ],
      );
    }
    return GainerSwipeToDelete(
      dismissKey: ValueKey('diary-${workout.workoutId}'),
      label: _deleteLabel,
      confirm: () => _confirmDelete(context, workout),
      onDeleted: () => viewModel.deleteWorkout(workout.workoutId),
      child: row,
    );
  }

  Future<void> _deleteAfterConfirmation(BuildContext context) async {
    if (await _confirmDelete(context, workout)) {
      await viewModel.deleteWorkout(workout.workoutId);
    }
  }

  Future<void> _showActions(BuildContext context) async {
    final action = await showGainerActionSheet<_DiaryAction>(
      context: context,
      title: workout.title,
      groups: [
        [
          // Das laufende Training lässt sich nicht wiederholen: Es kann nur ein
          // aktives Training geben.
          if (workout.endedAtUtc != null)
            const GainerSheetAction(
              label: 'Wiederholen',
              icon: CupertinoIcons.arrow_2_circlepath,
              value: _DiaryAction.repeat,
            ),
          const GainerSheetAction(
            label: 'Als Trainingsplan speichern',
            icon: CupertinoIcons.square_list,
            value: _DiaryAction.savePlan,
          ),
        ],
        [
          const GainerSheetAction(
            label: _deleteLabel,
            icon: CupertinoIcons.trash,
            value: _DiaryAction.delete,
            destructive: true,
          ),
        ],
      ],
    );
    if (!context.mounted) return;
    switch (action) {
      case _DiaryAction.repeat:
        await showRepeatWorkoutSheet(
          context,
          repository: viewModel.repository,
          activeWorkout: viewModel.activeWorkout,
          source: workout,
        );
        await viewModel.loadDiary();
      case _DiaryAction.savePlan:
        await saveWorkoutAsPlanFlow(
          context,
          repository: viewModel.repository,
          workout: workout,
        );
      case _DiaryAction.delete:
        await _deleteAfterConfirmation(context);
      case null:
        return;
    }
  }

  Widget _rowContent(BuildContext context, GainerColors colors) {
    final local = workout.startedAtUtc.toLocal();
    final ended = workout.endedAtUtc;
    final duration = ended == null
        ? 'läuft'
        : formatDurationMinutes(ended.difference(workout.startedAtUtc));
    return GainerPressable(
      onTap: editing ? null : () => onOpen(workout),
      onLongPress: editing ? null : () => _showActions(context),
      longPressLabel: 'Aktionen',
      semanticLabel: editing
          ? null
          : [
              workout.title,
              formatGermanLongDate(local),
              duration,
              for (final block in workout.exercises) _blockLine(block),
              ?formatMobilitySummary(workout.mobilityEntries),
            ].join(', '),
      child: Padding(
        padding: const EdgeInsets.all(GainerSpacing.m),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _DateBadge(local: local),
            const SizedBox(width: GainerSpacing.s),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _TitleWithDuration(
                    title: Text(
                      workout.title,
                      style: GainerTypography.cardTitle.copyWith(
                        color: colors.primaryText,
                      ),
                    ),
                    duration: duration,
                  ),
                  for (final block in workout.exercises) ...[
                    const SizedBox(height: GainerSpacing.xxs),
                    Text(
                      _blockLine(block),
                      style: GainerTypography.label.copyWith(
                        color: colors.secondaryText,
                      ),
                    ),
                  ],
                  if (formatMobilitySummary(workout.mobilityEntries)
                      case final mobility?) ...[
                    const SizedBox(height: GainerSpacing.xxs),
                    // Eigener Teil unter den Übungszeilen: Symbol vorn, Text
                    // in derselben Größe wie die Übungen.
                    Row(
                      key: ValueKey('diary-mobility-${workout.workoutId}'),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2, right: 6),
                          child: Icon(
                            CupertinoIcons.person_crop_circle_badge_checkmark,
                            size: GainerDesign.glyph(context, 13),
                            color: colors.secondaryText,
                          ),
                        ),
                        Flexible(
                          child: Text(
                            mobility,
                            style: GainerTypography.label.copyWith(
                              color: colors.secondaryText,
                              fontWeight: FontWeight.w500,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CardioRow extends StatelessWidget {
  const _CardioRow({
    required this.viewModel,
    required this.session,
    required this.editing,
    required this.onOpen,
  });

  final TrainingHomeViewModel viewModel;
  final CardioSession session;
  final bool editing;
  final ValueChanged<CardioSession>? onOpen;

  String get _title => session.activityType.label;

  /// „Ø 132 bpm · 78 % in Zone“; fehlende Teile entfallen.
  String? get _summary {
    final analysis = CardioAnalysis.of(session);
    // Ohne Pulsreihe (nachgetragen) gilt der gespeicherte Ø-Puls.
    final average = analysis.averageBpm?.round() ?? session.averageHeartRateBpm;
    final share = analysis.zoneShare;
    final parts = [
      if (average != null) 'Ø ${formatBpm(average)}',
      if (share != null) '${formatPercent(share)} in Zone',
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  Future<bool> _confirm(BuildContext context) => confirmGainerDelete(
    context,
    title: 'Einheit löschen?',
    message:
        '„$_title“ verschwindet sofort aus dem Tagebuch und wird beim nächsten Sync entfernt.',
    deleteLabel: _deleteLabel,
  );

  Future<void> _deleteAfterConfirmation(BuildContext context) async {
    if (await _confirm(context)) {
      await viewModel.deleteCardio(session.sessionId);
    }
  }

  Future<void> _showActions(BuildContext context) async {
    final action = await showGainerActionSheet<_DiaryAction>(
      context: context,
      title: _title,
      groups: [
        [
          const GainerSheetAction(
            label: _deleteLabel,
            icon: CupertinoIcons.trash,
            value: _DiaryAction.delete,
            destructive: true,
          ),
        ],
      ],
    );
    if (action == _DiaryAction.delete && context.mounted) {
      await _deleteAfterConfirmation(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final local = session.startedAtUtc.toLocal();
    final summary = _summary;
    final open = onOpen;
    final row = GainerPressable(
      onTap: editing || open == null ? null : () => open(session),
      onLongPress: editing ? null : () => _showActions(context),
      longPressLabel: 'Aktionen',
      semanticLabel: editing
          ? null
          : [
              _title,
              formatGermanLongDate(local),
              formatDurationMinutes(session.duration),
              ?summary,
            ].join(', '),
      child: Padding(
        padding: const EdgeInsets.all(GainerSpacing.m),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _DateBadge(local: local),
            const SizedBox(width: GainerSpacing.s),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _TitleWithDuration(
                    title: Row(
                      children: [
                        Icon(
                          cardioActivityIcon(session.activityType),
                          size: 16,
                          // Rot steht nur für Löschen und Fehler.
                          color: colors.secondaryText,
                        ),
                        const SizedBox(width: GainerSpacing.xxs),
                        Flexible(
                          child: Text(
                            _title,
                            style: GainerTypography.cardTitle.copyWith(
                              color: colors.primaryText,
                            ),
                          ),
                        ),
                      ],
                    ),
                    duration: formatDurationMinutes(session.duration),
                  ),
                  if (summary != null) ...[
                    const SizedBox(height: GainerSpacing.xxs),
                    Text(
                      summary,
                      style: GainerTypography.label.copyWith(
                        color: colors.secondaryText,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (editing) {
      return Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(left: GainerSpacing.s),
            child: GainerDeleteMinusButton(
              semanticLabel: '$_title löschen',
              onPressed: () => _deleteAfterConfirmation(context),
            ),
          ),
          Expanded(child: row),
        ],
      );
    }
    return GainerSwipeToDelete(
      dismissKey: ValueKey('diary-cardio-${session.sessionId}'),
      label: _deleteLabel,
      confirm: () => _confirm(context),
      onDeleted: () => viewModel.deleteCardio(session.sessionId),
      child: row,
    );
  }
}

/// „3 Sätze · Bankdrücken“.
String _blockLine(WorkoutBlock block) {
  final count = block.sets.length;
  return '$count ${count == 1 ? 'Satz' : 'Sätze'} · ${block.exerciseNameSnapshot}';
}

class _DateBadge extends StatelessWidget {
  const _DateBadge({required this.local});

  final DateTime local;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Container(
      width: 52,
      padding: const EdgeInsets.symmetric(vertical: GainerSpacing.xs),
      decoration: BoxDecoration(
        color: colors.elevatedSurface,
        borderRadius: BorderRadius.circular(GainerRadii.field),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            formatWeekdayShort(local),
            style: GainerTypography.caption.copyWith(
              color: colors.secondaryText,
            ),
          ),
          Text(
            '${local.day}',
            style: GainerTypography.value.copyWith(
              fontWeight: FontWeight.w600,
              color: colors.primaryText,
            ),
          ),
        ],
      ),
    );
  }
}

Future<bool> _confirmDelete(
  BuildContext context,
  Workout workout,
) => confirmGainerDelete(
  context,
  title: 'Training löschen?',
  message:
      '„${workout.title}“ verschwindet sofort aus dem Tagebuch und wird beim nächsten Sync entfernt.',
  deleteLabel: _deleteLabel,
);

/// Titel mit Dauer rechts; bei großer Schrift steht die Dauer unter dem
/// Titel, damit der Titel nicht mitten im Wort umbricht.
class _TitleWithDuration extends StatelessWidget {
  const _TitleWithDuration({required this.title, required this.duration});

  final Widget title;
  final String duration;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final text = Text(
      duration,
      style: GainerTypography.label.copyWith(color: colors.secondaryText),
    );
    if (MediaQuery.textScalerOf(context).scale(1) >= 1.5) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [title, text],
      );
    }
    return Row(
      children: [
        Expanded(child: title),
        const SizedBox(width: GainerSpacing.xs),
        text,
      ],
    );
  }
}
