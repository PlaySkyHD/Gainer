import '../../../domain/models/training/previous_values.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../../domain/models/training/workout_rules.dart';
import '../platform/watch_platform.dart';

/// Gewicht und Wiederholungen eines Satzes.
typedef SetValues = ({double? weightKg, int? repetitions});

/// Merkt sich je Satz des aktiven Trainings, wann das iPhone Gewicht oder
/// Wiederholungen zuletzt geändert hat (#832). Nur im Speicher: Ein neues
/// Training oder ein Neustart beginnt ohne Zeiten, beim ersten Blick auf ein
/// Training zählen vorhandene Werte nicht als Änderung.
class WatchSetChangeTracker {
  WatchSetChangeTracker(this._clock);

  final DateTime Function() _clock;
  String? _workoutId;
  final Map<String, SetValues> _values = {};
  final Map<String, DateTime> _changedAt = {};

  /// Vergleicht [workout] mit dem zuletzt gesehenen Stand und merkt jeden
  /// geänderten Satz mit der aktuellen Zeit, ebenso neue Sätze mit Werten.
  void observe(Workout workout) {
    final first = _workoutId != workout.workoutId;
    if (first) {
      _workoutId = workout.workoutId;
      _values.clear();
      _changedAt.clear();
    }
    final now = _clock().toUtc();
    final seen = <String>{};
    for (final block in workout.exercises) {
      for (final set in block.sets) {
        seen.add(set.setId);
        _observeSet(set, now, first: first);
      }
    }
    _values.removeWhere((setId, _) => !seen.contains(setId));
    _changedAt.removeWhere((setId, _) => !seen.contains(setId));
  }

  void _observeSet(LoggedSet set, DateTime now, {required bool first}) {
    final SetValues values = (
      weightKg: set.weightKg,
      repetitions: set.repetitions,
    );
    final before = _values[set.setId];
    _values[set.setId] = values;
    if (first) return;
    final changed = before == null
        ? values.weightKg != null || values.repetitions != null
        : before != values;
    if (changed) _changedAt[set.setId] = now;
  }

  /// Letzte Änderung des Satzes am iPhone; null ohne.
  DateTime? changedAt(String setId) => _changedAt[setId];
}

/// „Letzte Änderung gilt“ (#832): Mit Drehung gelten die Werte der Uhr, wenn
/// sie nach der letzten iPhone-Änderung liegt; ohne Drehung nur, wenn das
/// iPhone den Satz nicht geändert hat. Gleiche Zeit gilt für das iPhone.
bool watchValuesWin({DateTime? editedAt, DateTime? changedAt}) {
  if (editedAt == null) return changedAt == null;
  return changedAt == null || editedAt.isAfter(changedAt);
}

/// Werte der Uhr nach den Regeln einer Eingabe am iPhone: Wiederholungen 1
/// bis [maxRepetitions], Gewicht leer oder endlich von 0 bis [maxWeightKg].
/// Null verwirft den ganzen Befehl.
SetValues? validWatchValues(WatchSetValues values) {
  final repetitions = values.repetitions;
  final weightKg = values.weightKg;
  if (repetitions == null || repetitions < 1 || repetitions > maxRepetitions) {
    return null;
  }
  if (weightKg != null &&
      (!weightKg.isFinite || weightKg < 0 || weightKg > maxWeightKg)) {
    return null;
  }
  return (weightKg: weightKg, repetitions: repetitions);
}

/// Werte-Eingabe der Uhr für den offenen Satz an Stelle [index] von [block].
/// Startwerte je Feld: Wert im Satz, Vorwert [previous] derselben Position,
/// sonst der letzte erfasste Satz desselben Satztyps davor in der Übung.
/// Übungen ohne Gewicht bekommen kein Startgewicht.
WatchSetInput watchSetInput({
  required WorkoutBlock block,
  required int index,
  required LoggedSet? previous,
  required WeightUnit unit,
  required DateTime? changedAt,
}) {
  final kind = block.exerciseTypeSnapshot;
  final set = block.sets[index];
  final earlier = _lastRecordedBefore(block, index);
  return WatchSetInput(
    exerciseKind: kind,
    weightUnit: unit,
    weightKg: kind == ExerciseKind.bodyweightOnly
        ? null
        : set.weightKg ?? previous?.weightKg ?? earlier?.weightKg,
    repetitions:
        set.repetitions ?? previous?.repetitions ?? earlier?.repetitions,
    previousText: previousSetText(previous, kind, unit),
    valuesChangedAtUtc: changedAt,
  );
}

/// Letzter erfasster Satz vor [index] mit demselben Satztyp, damit ein
/// Aufwärmsatz keinen Arbeitssatz vorbelegt.
LoggedSet? _lastRecordedBefore(WorkoutBlock block, int index) {
  final type = block.sets[index].setType;
  for (var i = index - 1; i >= 0; i--) {
    final candidate = block.sets[i];
    if (candidate.setType == type &&
        isSetRecorded(candidate, block.exerciseTypeSnapshot)) {
      return candidate;
    }
  }
  return null;
}
