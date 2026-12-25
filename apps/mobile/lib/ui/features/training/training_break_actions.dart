import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../../data/repositories/training/training_log_repository.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../core/components/components.dart';
import 'training_break_sheet.dart';
import 'training_plans_view_model.dart';

/// Aktion zur Pause auf der Karte „Heute“ (Spec „Pause auf der Heute-Karte“).
enum TrainingBreakChoice { add, edit, end }

/// Aktionen der Karte „Heute“, die kein einzelnes geplantes Training
/// betreffen: „Überspringen“ und „Als Nächstes festlegen“ der Reihenfolge
/// sowie die Pause in jedem Modus.
typedef TodayCardActions = ({
  ValueChanged<SequenceAction> onSequence,
  ValueChanged<TrainingBreakChoice> onBreak,
});

/// Ist heute Pause: „Pause ändern…“ und „Pause beenden“, sonst „Pause
/// eintragen…“.
List<GainerSheetAction<TrainingBreakChoice>> trainingBreakEntries(
  TrainingScheduleProjection projection,
) => projection.breakOn(projection.today) == null
    ? const [
        GainerSheetAction(
          label: 'Pause eintragen…',
          icon: CupertinoIcons.pause_circle,
          value: TrainingBreakChoice.add,
        ),
      ]
    : const [
        GainerSheetAction(
          label: 'Pause ändern…',
          icon: CupertinoIcons.calendar,
          value: TrainingBreakChoice.edit,
        ),
        GainerSheetAction(
          label: 'Pause beenden',
          icon: CupertinoIcons.play_circle,
          value: TrainingBreakChoice.end,
        ),
      ];

/// Dieselben Aktionen als letzter Abschnitt des Pull-downs „…“.
GainerMenuSection trainingBreakMenuSection(
  TrainingScheduleProjection projection,
  ValueChanged<TrainingBreakChoice> onBreak,
) => GainerMenuSection(
  items: [
    for (final entry in trainingBreakEntries(projection))
      GainerMenuItem(
        key: ValueKey('training-break-${entry.value.name}'),
        label: entry.label,
        icon: entry.icon,
        onPressed: () => onBreak(entry.value),
      ),
  ],
);

/// Führt [choice] für heute aus: öffnet das Sheet der Pause oder beendet die
/// laufende. Liefert true, wenn neu geladen werden soll.
Future<bool> applyTrainingBreakChoice(
  BuildContext context, {
  required TrainingLogRepository repository,
  required TrainingScheduleProjection projection,
  required TrainingBreakChoice choice,
}) async {
  if (choice == TrainingBreakChoice.add) {
    return showTrainingBreakSheet(context, repository: repository);
  }
  final current = projection.breakOn(projection.today);
  // Der Stand kann sich seit dem Öffnen des Menüs geändert haben.
  if (current == null) return true;
  if (choice == TrainingBreakChoice.edit) {
    return showTrainingBreakSheet(
      context,
      repository: repository,
      existing: current,
    );
  }
  try {
    await repository.schedule.endBreak(current);
    if (context.mounted) {
      unawaited(showGainerConfirmation(context, 'Pause beendet'));
    }
  } catch (error) {
    if (context.mounted) {
      await showGainerStackedDialog<bool>(
        context: context,
        title: 'Nicht geändert',
        message: planErrorMessage(
          error,
          'Die Pause konnte nicht beendet werden.',
        ),
        actions: const [GainerDialogAction(label: 'OK', value: true)],
      );
    }
  }
  return true;
}
