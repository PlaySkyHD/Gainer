import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../data/repositories/training/training_log_repository.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../core/components/components.dart';
import 'training_plans_view_model.dart';
import 'training_schedule_format.dart';

/// Tagesaktion eines geplanten Trainings, wie sie das Menü „…“ der Karte
/// „Heute“ und das Kontext-Sheet anbieten.
enum ScheduledTrainingChoice { move, skip, catchUp, continueFromToday, undo }

/// Schlüssel der Zone, in der das Menü der Karte „Heute“ seine Wahl an
/// [showScheduledTrainingActions] weitergibt.
final Object _choiceZoneKey = Object();

/// Ruft [run] so auf, dass ein darin synchron gestartetes
/// [showScheduledTrainingActions] [choice] ausführt, statt erst ein Sheet zu
/// zeigen. So bleibt die Rückmeldung `ValueChanged<ScheduledTraining>` der
/// Karte für alle Aufrufer gleich. Die Wahl gilt nur in dieser Zone und
/// verfällt mit ihr; ein späteres langes Drücken zeigt wieder das Sheet.
void runWithScheduledTrainingChoice(
  ScheduledTrainingChoice choice,
  void Function() run,
) => runZoned(run, zoneValues: {_choiceZoneKey: choice});

/// Ein Eintrag der Tagesaktionen mit Beschriftung, Symbol und Hinweis.
typedef ScheduledTrainingMenuEntry = ({
  ScheduledTrainingChoice choice,
  String label,
  IconData icon,
  String? hint,
});

/// Die nach `training-schedule` zulässigen Tagesaktionen für [training], in
/// der Reihenfolge des Sheets; „Aufheben“ steht am Ende.
List<ScheduledTrainingMenuEntry> scheduledTrainingMenuEntries(
  TrainingScheduleProjection projection,
  ScheduledTraining training,
) {
  final actions = projection.actionsFor(training);
  return [
    for (final group in _mainGroups(
      projection,
      training,
      actions,
      _moves(actions),
    ))
      for (final action in group)
        (
          choice: action.value,
          label: action.label,
          icon: action.icon,
          hint: action.hint,
        ),
  ];
}

List<ScheduleAction> _moves(List<ScheduleAction> actions) => [
  for (final action in actions)
    if (action.kind == ScheduleActionKind.shiftRhythm ||
        action.kind == ScheduleActionKind.moveSingle)
      action,
];

/// Ob [choice] für die zulässigen [actions] noch angeboten würde.
bool _allows(
  ScheduledTrainingChoice choice,
  List<ScheduleAction> actions,
  List<ScheduleAction> moves,
) {
  bool has(ScheduleActionKind kind) => actions.any((a) => a.kind == kind);
  return switch (choice) {
    ScheduledTrainingChoice.move => moves.isNotEmpty,
    ScheduledTrainingChoice.skip => has(ScheduleActionKind.skip),
    ScheduledTrainingChoice.catchUp => has(ScheduleActionKind.catchUpToday),
    ScheduledTrainingChoice.continueFromToday => has(
      ScheduleActionKind.continueFromToday,
    ),
    ScheduledTrainingChoice.undo => has(ScheduleActionKind.undo),
  };
}

/// Tagesaktionen für ein geplantes Training (D7). Ohne vorab gewählte Aktion
/// zeigt es ein Kontext-Sheet (langes Drücken, VoiceOver); hat das Menü „…“
/// sie schon gewählt ([runWithScheduledTrainingChoice]), wird sie nach
/// erneuter Prüfung direkt ausgeführt. Angeboten wird nur, was nach
/// `training-schedule` zulässig ist; ohne zulässige Aktion geschieht nichts.
/// Jede Aktion schreibt sofort lokal. Liefert true, wenn der Rhythmus
/// geändert wurde.
Future<bool> showScheduledTrainingActions(
  BuildContext context, {
  required TrainingLogRepository repository,
  required TrainingScheduleProjection projection,
  required ScheduledTraining training,
}) async {
  // Synchron lesen: Nach dem ersten await gälte sonst womöglich eine andere
  // Zone.
  final preselected = Zone.current[_choiceZoneKey] as ScheduledTrainingChoice?;
  final actions = projection.actionsFor(training);
  if (actions.isEmpty) return false;
  final moves = _moves(actions);

  final ScheduledTrainingChoice? choice;
  if (preselected != null) {
    // Der Stand kann sich seit dem Öffnen des Menüs geändert haben.
    if (!_allows(preselected, actions, moves)) return false;
    choice = preselected;
  } else {
    choice = await showGainerActionSheet<ScheduledTrainingChoice>(
      context: context,
      title: '${training.planName} · ${scheduleDateLabel(training.date)}',
      groups: _mainGroups(projection, training, actions, moves),
    );
  }
  if (choice == null || !context.mounted) return false;

  final ScheduleAction? action = switch (choice) {
    ScheduledTrainingChoice.move => await _chooseMove(
      context,
      projection,
      training,
      moves,
    ),
    ScheduledTrainingChoice.skip => const ScheduleAction.skip(),
    ScheduledTrainingChoice.catchUp => const ScheduleAction.catchUpToday(),
    ScheduledTrainingChoice.continueFromToday =>
      const ScheduleAction.continueFromToday(),
    ScheduledTrainingChoice.undo => const ScheduleAction.undo(),
  };
  if (action == null || !context.mounted) return false;

  return _applyAction(context, repository, training, action);
}

List<List<GainerSheetAction<ScheduledTrainingChoice>>> _mainGroups(
  TrainingScheduleProjection projection,
  ScheduledTraining training,
  List<ScheduleAction> actions,
  List<ScheduleAction> moves,
) {
  bool has(ScheduleActionKind kind) => actions.any((a) => a.kind == kind);
  return [
    [
      if (moves.isNotEmpty)
        const GainerSheetAction(
          label: 'Verschieben…',
          icon: CupertinoIcons.arrow_right_arrow_left,
          value: ScheduledTrainingChoice.move,
        ),
      if (has(ScheduleActionKind.skip))
        const GainerSheetAction(
          label: 'Überspringen',
          icon: CupertinoIcons.forward_end,
          value: ScheduledTrainingChoice.skip,
          hint: 'Alle anderen Tage bleiben, wie sie sind.',
        ),
      if (has(ScheduleActionKind.catchUpToday))
        const GainerSheetAction(
          label: 'Heute nachholen',
          icon: CupertinoIcons.arrow_counterclockwise,
          value: ScheduledTrainingChoice.catchUp,
          hint: 'Nur dieses Training liegt dann auf heute.',
        ),
      if (has(ScheduleActionKind.continueFromToday))
        const GainerSheetAction(
          label: 'Ab heute weiter',
          icon: CupertinoIcons.arrow_right_circle,
          value: ScheduledTrainingChoice.continueFromToday,
          hint: 'Der Rhythmus rückt nach, die Tage davor sind pausiert.',
        ),
    ],
    if (has(ScheduleActionKind.undo))
      [
        GainerSheetAction(
          label: 'Aufheben',
          icon: CupertinoIcons.arrow_uturn_left,
          value: ScheduledTrainingChoice.undo,
          hint: training.status == ScheduledTrainingStatus.skipped
              ? 'Das Training ist wieder geplant.'
              : 'Das Training liegt wieder auf '
                    '${scheduleDayShort(training.originDate, projection.today)}.',
        ),
      ],
  ].where((group) => group.isNotEmpty).toList();
}

Future<bool> _applyAction(
  BuildContext context,
  TrainingLogRepository repository,
  ScheduledTraining training,
  ScheduleAction action,
) async {
  try {
    final result = await repository.schedule.applyAction(training, action);
    if (!result.applied && context.mounted) {
      await _showNotChanged(context, result.message!);
    }
    // Auch ohne Änderung neu laden: Der angezeigte Stand ist veraltet.
    return true;
  } catch (error) {
    if (context.mounted) {
      await _showNotChanged(
        context,
        planErrorMessage(error, 'Der Rhythmus konnte nicht geändert werden.'),
      );
    }
    return false;
  }
}

Future<void> _showNotChanged(BuildContext context, String message) =>
    showGainerStackedDialog<bool>(
      context: context,
      title: 'Nicht geändert',
      message: message,
      actions: const [GainerDialogAction(label: 'OK', value: true)],
    );

String? _shiftHint(
  TrainingScheduleProjection projection,
  ScheduledTraining training,
  int days,
) {
  final voided = projection.exceptionsVoidedByShift(training.date, days);
  if (voided == 0) return 'Dieses und alle folgenden Trainings rücken nach.';
  if (voided == 1) {
    return 'Alle folgenden rücken nach. Eine spätere Verschiebung entfällt.';
  }
  return 'Alle folgenden rücken nach. $voided spätere Verschiebungen entfallen.';
}

Future<ScheduleAction?> _chooseMove(
  BuildContext context,
  TrainingScheduleProjection projection,
  ScheduledTraining training,
  List<ScheduleAction> moves,
) {
  final today = projection.today;
  final shifts = [
    for (final action in moves)
      if (action.kind == ScheduleActionKind.shiftRhythm) action,
  ];
  final singles = [
    for (final action in moves)
      if (action.kind == ScheduleActionKind.moveSingle) action,
  ];

  return showGainerActionSheet<ScheduleAction>(
    context: context,
    title: 'Verschieben',
    groups: [
      if (shifts.isNotEmpty)
        [
          for (final action in shifts)
            GainerSheetAction(
              label: action.days == 1
                  ? 'Rhythmus +1 Tag'
                  : 'Rhythmus +${action.days} Tage',
              icon: CupertinoIcons.calendar_badge_plus,
              value: action,
              hint: _shiftHint(projection, training, action.days!),
            ),
        ],
      [
        for (final action in singles)
          GainerSheetAction(
            label:
                'Nur dieses auf ${scheduleDayShort(action.targetDate!, today)}',
            icon: CupertinoIcons.arrow_right,
            value: action,
          ),
      ],
    ],
  );
}
