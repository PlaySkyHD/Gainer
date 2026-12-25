import 'dart:async';

import '../../../domain/models/training/workout_model.dart';
import '../../../domain/models/training/workout_rules.dart';
import '../../../ui/features/training/active_workout_controller.dart';
import '../../../ui/features/training/workout_view_model.dart';
import '../../repositories/training/training_log_repository.dart';
import '../platform/watch_platform.dart';
import 'watch_set_values.dart';

/// Ausgang von „Satz erledigt“ außerhalb der App.
enum SetCommandOutcome {
  /// Der Satz ist gespeichert und erfasst.
  recorded,

  /// Der Befehl passt nicht mehr zum Training; nichts hat sich geändert.
  rejected,

  /// Der Satz ist nicht gespeichert.
  failed,
}

/// „Satz erledigt“ von Apple Watch (#832) und Live-Aktivität (#1188) für das
/// aktive Training eines Kontos. Beide teilen Prüfregeln, Änderungszeiten und
/// Reihenfolge: Befehle laufen nacheinander, sonst überschriebe ein ViewModel
/// den Stand des anderen.
class WorkoutSetCommands {
  WorkoutSetCommands({
    required this.training,
    required this.activeWorkout,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       changes = WatchSetChangeTracker(clock ?? DateTime.now);

  final TrainingLogRepository training;
  final ActiveWorkoutController activeWorkout;
  final DateTime Function() _clock;

  /// Änderungszeiten der Sätze am iPhone für „Letzte Änderung gilt“ (#832).
  final WatchSetChangeTracker changes;

  /// Endet, wenn der Pausentimer den zuletzt erfassten Satz übernommen hat.
  Future<void> get restUpdated => activeWorkout.lastRestUpdate;

  Future<void>? _tail;

  /// Führt [action] für das Training [workoutId] nach allen früheren Befehlen
  /// aus und erst, wenn kein Trainingsscreen mehr lädt und kein geschlossener
  /// mehr speichert. [action] wählt ohne eigenes Warten davor zwischen offenem
  /// Screen und [withViewModel]; ein inzwischen öffnender Screen läse sonst
  /// einen überholten Stand.
  Future<T> run<T>(String workoutId, Future<T> Function() action) {
    // Ohne laufenden Befehl sofort in der Zone des Aufrufers starten, wie
    // `TrainingLogRepository._serialStart`.
    final previous = _tail;
    final result = previous == null
        ? _whenReady(workoutId, action)
        : previous.then((_) => _whenReady(workoutId, action));
    final tail = result.then<void>((_) {}, onError: (Object _) {});
    _tail = tail;
    unawaited(
      tail.whenComplete(() {
        if (identical(_tail, tail)) _tail = null;
      }),
    );
    return result;
  }

  Future<T> _whenReady<T>(String workoutId, Future<T> Function() action) async {
    while (true) {
      final busy = activeWorkout.readyForCommand(workoutId);
      if (busy == null) return action();
      await busy;
    }
  }

  /// Trägt [values] in den Satz [setId] des aktiven Trainings [workoutId] ein,
  /// geprüft wie eine Eingabe am iPhone. Nächster offener Satz: Gelten die
  /// Werte des Befehls, ersetzen sie beide Felder, sonst füllen sie nur leere.
  /// Schon erfasster Satz: Nur eine Eingabe nach der letzten iPhone-Änderung
  /// ersetzt die Werte, mit [onlyOpen] gar keine. Jeder andere Satz wird
  /// verworfen. Nach [expiresAt] ändert der Befehl nichts mehr und gilt als
  /// gescheitert.
  Future<SetCommandOutcome> complete(
    String workoutId,
    String? setId,
    WatchSetValues values, {
    bool onlyOpen = false,
    DateTime? expiresAt,
  }) async {
    if (_expired(expiresAt)) return SetCommandOutcome.failed;
    final workout = _activeWorkout(workoutId);
    if (workout == null) return SetCommandOutcome.rejected;
    final valid = validWatchValues(values);
    if (valid == null || setId == null) return SetCommandOutcome.rejected;
    final target = _target(workout, setId);
    if (target == null || (onlyOpen && target.recorded)) {
      return SetCommandOutcome.rejected;
    }
    changes.observe(workout);
    final wins = watchValuesWin(
      editedAt: values.editedAtUtc,
      changedAt: changes.changedAt(setId),
    );
    if (target.recorded && (values.editedAtUtc == null || !wins)) {
      return SetCommandOutcome.rejected;
    }
    final blockId = target.blockId;
    final screen = activeWorkout.screenFor(workoutId);
    if (screen != null) {
      await screen.applySetValues(blockId, setId, valid, onlyEmpty: !wins);
    } else {
      await withViewModel(workoutId, (model) async {
        // Das Lesen kann hinter anderer Datenbankarbeit gewartet haben.
        if (_expired(expiresAt)) return false;
        return model.applySetValues(blockId, setId, valid, onlyEmpty: !wins);
      });
    }
    // Das Speichern liest das aktive Training neu; nur dieser Stand zählt.
    return _outcome(workoutId, setId);
  }

  bool _expired(DateTime? expiresAt) =>
      expiresAt != null && !_clock().isBefore(expiresAt);

  /// Das laufende Training, wenn es [workoutId] ist; sonst null.
  Workout? _activeWorkout(String workoutId) {
    final workout = activeWorkout.active;
    return workout != null && workout.isActive && workout.workoutId == workoutId
        ? workout
        : null;
  }

  /// Kurzlebiges ViewModel, wenn der Trainingsscreen nicht offen ist. Es liest
  /// nur lokale Daten.
  Future<void> withViewModel(
    String workoutId,
    Future<Object?> Function(WorkoutViewModel model) action,
  ) => activeWorkout.editWithoutScreen(workoutId, () async {
    final model = WorkoutViewModel(
      repository: training,
      activeWorkout: activeWorkout,
      workoutId: workoutId,
    );
    try {
      await model.loadLocal();
      if (model.workout?.isActive ?? false) await action(model);
    } finally {
      model.dispose();
    }
  });

  /// Übung des Satzes [setId] und ob er schon erfasst ist; null, wenn er
  /// weder der nächste offene noch erfasst ist.
  ({String blockId, bool recorded})? _target(Workout workout, String setId) {
    final open = nextOpenSet(workout, pendingSetId: activeWorkout.pendingSetId);
    if (open != null && open.block.sets[open.position - 1].setId == setId) {
      return (blockId: open.block.workoutExerciseId, recorded: false);
    }
    final block = _recordedBlock(workout, setId);
    return block == null
        ? null
        : (blockId: block.workoutExerciseId, recorded: true);
  }

  SetCommandOutcome _outcome(String workoutId, String setId) {
    final workout = activeWorkout.active;
    final recorded =
        workout != null &&
        workout.workoutId == workoutId &&
        _recordedBlock(workout, setId) != null;
    return recorded ? SetCommandOutcome.recorded : SetCommandOutcome.failed;
  }

  /// Übung, in der der Satz [setId] erfasst ist; sonst null.
  WorkoutBlock? _recordedBlock(Workout workout, String setId) {
    for (final block in workout.exercises) {
      for (final set in block.sets) {
        if (set.setId != setId) continue;
        return isSetRecorded(set, block.exerciseTypeSnapshot) ? block : null;
      }
    }
    return null;
  }
}
