import 'package:flutter/cupertino.dart';

import '../../../data/repositories/training/training_log_repository.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../core/components/components.dart';
import 'training_break_actions.dart';
import 'training_plans_view_model.dart';
import 'training_schedule_format.dart';

/// Beschriftung der Aktion „Überspringen“ in Menü und Kontext-Sheet.
const _skipLabel = 'Überspringen';

/// Tagesaktion eines geplanten Trainings, wie sie das Menü „…“ der Karte
/// „Heute“ und das Kontext-Sheet anbieten.
enum ScheduledTrainingChoice { move, skip, catchUp, continueFromToday, undo }

/// Rückmeldung der Tagesaktionen für [training]. [choice] ist die im Menü
/// „…“ schon gewählte Aktion; ohne Wert (langes Drücken, VoiceOver-Aktion,
/// Planzeile) zeigt [showScheduledTrainingActions] erst das Kontext-Sheet.
typedef ScheduledTrainingActionsCallback = void Function(
  ScheduledTraining training, {
  ScheduledTrainingChoice? choice,
});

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
  return [
    for (final group in _mainGroupsOf(projection, training))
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

/// Pull-down-Abschnitte der Reihenfolge (Spec „Überspringen und als
/// Nächstes festlegen“): „Überspringen“ mit dem dann folgenden Plan als
/// Untertitel, sofern es einen anderen gibt, und „Als Nächstes festlegen“
/// mit den aktiven Plänen der Liste, der aktuelle mit Haken. Leer, wenn
/// nichts dran ist. Verschieben und Nachholen gibt es hier nicht.
List<GainerMenuSection> sequenceMenuSections(
  TrainingScheduleProjection projection,
  ValueChanged<SequenceAction> onAction,
) {
  final current = projection.nextInSequence();
  if (current == null) return const [];
  final skipTarget = projection.sequenceSkipTarget();
  return [
    if (skipTarget != null)
      GainerMenuSection(
        items: [
          GainerMenuItem(
            key: const ValueKey('sequence-skip'),
            label: _skipLabel,
            icon: CupertinoIcons.forward_end,
            subtitle: 'Danach: ${projection.planName(skipTarget)}',
            onPressed: () => onAction(SequenceAction.skip(current)),
          ),
        ],
      ),
    GainerMenuSection(
      title: 'Als Nächstes festlegen',
      items: [
        for (final planId in projection.sequencePlans)
          GainerMenuItem(
            key: ValueKey('sequence-next-$planId'),
            label: projection.planName(planId),
            checked: planId == current,
            onPressed: () => onAction(SequenceAction.setNext(planId)),
          ),
      ],
    ),
  ];
}

/// Kontext-Sheet der Karte „Heute“ für langes Drücken und die
/// VoiceOver-Aktion „Tagesaktionen“ bei geplanten Tagen: die Aktionen des
/// einen Trainings aus [actionable], bei mehreren erst deren Auswahl, und
/// danach die Pause wie im Pull-down „…“.
Future<void> showTodayActions(
  BuildContext context, {
  required TrainingScheduleProjection projection,
  required List<ScheduledTraining> actionable,
  required ScheduledTrainingActionsCallback onActions,
  ValueChanged<TrainingBreakChoice>? onBreak,
}) async {
  final today = projection.today;
  final single = actionable.length == 1 ? actionable.single : null;
  GainerSheetAction<VoidCallback> entry<T>(
    GainerSheetAction<T> action,
    VoidCallback run,
  ) => GainerSheetAction(
    label: action.label,
    icon: action.icon,
    value: run,
    hint: action.hint,
  );
  final chosen = await showGainerActionSheet<VoidCallback>(
    context: context,
    title: switch (single) {
      final training? =>
        '${training.planName} · ${scheduleDateLabel(training.date)}',
      null when projection.breakOn(today) != null => 'Pause',
      null => 'Heute',
    },
    groups: [
      if (single != null)
        for (final group in _mainGroupsOf(projection, single))
          [
            for (final action in group)
              entry(action, () => onActions(single, choice: action.value)),
          ]
      else if (actionable.isNotEmpty)
        [
          for (final training in actionable)
            GainerSheetAction(
              label: training.planName,
              icon: CupertinoIcons.flame,
              value: () => onActions(training),
              hint: scheduledStatusLabel(training, today),
            ),
        ],
      if (onBreak != null)
        [
          for (final action in trainingBreakEntries(projection))
            entry(action, () => onBreak(action.value)),
        ],
    ],
  );
  chosen?.call();
}

/// Auswahl im Kontext-Sheet der Reihenfolge.
enum _SequenceChoice { skip, setNext, pause }

/// Kontext-Sheet der Reihenfolge für langes Drücken und die VoiceOver-Aktion
/// „Tagesaktionen“: dieselben Aktionen wie [sequenceMenuSections] und danach
/// die Pause. „Überspringen“ nennt den dann folgenden Plan als Hinweis; „Als
/// Nächstes festlegen…“ öffnet wie „Verschieben…“ ein zweites Sheet mit den
/// aktiven Plänen der Liste, der aktuelle mit Haken. Meldet die gewählte
/// Aktion an [actions].
Future<void> showSequenceActions(
  BuildContext context,
  TrainingScheduleProjection projection,
  TodayCardActions actions,
) async {
  final current = projection.nextInSequence();
  if (current == null || projection.breakOn(projection.today) != null) {
    return showTodayActions(
      context,
      projection: projection,
      actionable: const [],
      onActions: (_, {choice}) {},
      onBreak: actions.onBreak,
    );
  }
  final skipTarget = projection.sequenceSkipTarget();
  final chosen = await showGainerActionSheet<_SequenceChoice>(
    context: context,
    title: 'Als Nächstes: ${projection.planName(current)}',
    groups: [
      [
        if (skipTarget != null)
          GainerSheetAction(
            label: _skipLabel,
            icon: CupertinoIcons.forward_end,
            value: _SequenceChoice.skip,
            hint: 'Danach: ${projection.planName(skipTarget)}',
          ),
        const GainerSheetAction(
          label: 'Als Nächstes festlegen…',
          icon: CupertinoIcons.list_number,
          value: _SequenceChoice.setNext,
        ),
      ],
      [
        for (final action in trainingBreakEntries(projection))
          GainerSheetAction(
            label: action.label,
            icon: action.icon,
            value: _SequenceChoice.pause,
          ),
      ],
    ],
  );
  if (chosen == null || !context.mounted) return;
  switch (chosen) {
    case _SequenceChoice.skip:
      actions.onSequence(SequenceAction.skip(current));
    case _SequenceChoice.pause:
      actions.onBreak(TrainingBreakChoice.add);
    case _SequenceChoice.setNext:
      final planId = await _chooseNextPlan(context, projection, current);
      if (planId != null) actions.onSequence(SequenceAction.setNext(planId));
  }
}

Future<String?> _chooseNextPlan(
  BuildContext context,
  TrainingScheduleProjection projection,
  String current,
) => showGainerActionSheet<String>(
  context: context,
  title: 'Als Nächstes festlegen',
  groups: [
    [
      for (final planId in projection.sequencePlans)
        GainerSheetAction(
          label: projection.planName(planId),
          icon: planId == current
              ? CupertinoIcons.checkmark
              : CupertinoIcons.flame,
          value: planId,
          hint: planId == current ? 'Ist gerade als Nächstes dran.' : null,
        ),
    ],
  ],
);

/// Führt eine Tagesaktion der Reihenfolge sofort aus, ohne weiteres Sheet.
/// Hat sich „als Nächstes“ seit dem Öffnen geändert, erklärt ein Hinweis,
/// dass nichts geändert wurde. Liefert true, wenn neu geladen werden soll.
Future<bool> applySequenceAction(
  BuildContext context, {
  required TrainingLogRepository repository,
  required SequenceAction action,
}) async {
  try {
    final result = await repository.schedule.applySequenceAction(action);
    if (!result.applied && context.mounted) {
      await _showNotChanged(context, result.message!);
    }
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

/// Tagesaktionen für ein geplantes Training (D7). Ohne vorab gewählte Aktion
/// zeigt es ein Kontext-Sheet (langes Drücken, VoiceOver); hat das Menü „…“
/// sie schon gewählt ([choice]), wird sie nach erneuter Prüfung direkt
/// ausgeführt. Angeboten wird nur, was nach `training-schedule` zulässig
/// ist; ohne zulässige Aktion geschieht nichts. Jede Aktion schreibt sofort
/// lokal. Liefert true, wenn der Rhythmus geändert wurde.
Future<bool> showScheduledTrainingActions(
  BuildContext context, {
  required TrainingLogRepository repository,
  required TrainingScheduleProjection projection,
  required ScheduledTraining training,
  ScheduledTrainingChoice? choice,
}) async {
  final actions = projection.actionsFor(training);
  if (actions.isEmpty) return false;
  final moves = _moves(actions);

  final ScheduledTrainingChoice? chosen;
  if (choice != null) {
    // Der Stand kann sich seit dem Öffnen des Menüs geändert haben.
    if (!_allows(choice, actions, moves)) return false;
    chosen = choice;
  } else {
    chosen = await showGainerActionSheet<ScheduledTrainingChoice>(
      context: context,
      title: '${training.planName} · ${scheduleDateLabel(training.date)}',
      groups: _mainGroups(projection, training, actions, moves),
    );
  }
  if (chosen == null || !context.mounted) return false;

  final ScheduleAction? action = switch (chosen) {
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

List<List<GainerSheetAction<ScheduledTrainingChoice>>> _mainGroupsOf(
  TrainingScheduleProjection projection,
  ScheduledTraining training,
) {
  final actions = projection.actionsFor(training);
  return _mainGroups(projection, training, actions, _moves(actions));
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
          label: _skipLabel,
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
          hint: 'Der Rhythmus rückt nach, die Tage davor bleiben frei.',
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
