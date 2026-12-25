import '../../../domain/models/training/previous_values.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../../domain/models/training/workout_model.dart';
import '../../../domain/models/training/workout_rules.dart';
import '../platform/watch_platform.dart';

/// Merkt sich je Satz des aktiven Trainings, wann das iPhone einen Wert
/// zuletzt geändert hat (#832). Nur im Speicher: Ein neues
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
    final values = set.values;
    final before = _values[set.setId];
    _values[set.setId] = values;
    if (first) return;
    final changed = before == null ? values != noSetValues : before != values;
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
/// bis [maxRepetitions], Dauer und Strecke in ihren Grenzen, mindestens eins
/// davon; Gewicht leer oder endlich von 0 bis [maxWeightKg]. Null verwirft den
/// ganzen Befehl. Ob die Werte zur Übung passen, prüft die Übernahme.
SetValues? validWatchValues(WatchSetValues values) {
  final repetitions = values.repetitions;
  final weightKg = values.weightKg;
  final duration = values.durationSeconds;
  final distance = values.distanceMeters;
  if ((repetitions == null && duration == null && distance == null) ||
      !_isWithin(repetitions, maxRepetitions) ||
      !_isWithin(duration, maxSetDurationSeconds) ||
      !_isWithin(distance, maxSetDistanceMeters)) {
    return null;
  }
  if (weightKg != null &&
      (!weightKg.isFinite || weightKg < 0 || weightKg > maxWeightKg)) {
    return null;
  }
  return (
    weightKg: weightKg,
    repetitions: repetitions,
    durationSeconds: duration,
    distanceMeters: distance,
  );
}

bool _isWithin(int? value, int max) =>
    value == null || (value >= 1 && value <= max);

/// Vorwert, wie die Uhr ihn als Text zeigt: beim Tragen genau ein Maß, die
/// Strecke, außer er hat nur eine Dauer.
LoggedSet watchPrevious(LoggedSet previous, ExerciseKind kind) =>
    kind == ExerciseKind.carry && previous.distanceMeters != null
    ? previous.copyWithMeasured((
        durationSeconds: null,
        distanceMeters: previous.distanceMeters,
      ))
    : previous;

/// Werte-Eingabe der Uhr für den offenen Satz an Stelle [index] von [block].
/// Startwerte je Feld: Wert im Satz, Vorwert [previous] derselben Position,
/// sonst der letzte erfasste Satz desselben Satztyps davor in der Übung.
/// Übungen ohne Gewicht bekommen kein Startgewicht. Dauer und Strecke kommen
/// gemeinsam aus der ersten Quelle, die eine davon hat, damit die Uhr das Maß
/// zeigt, das dort gilt.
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
  final measured = kind.hasRepetitions
      ? null
      : [set, previous, earlier].nonNulls.where(_isMeasured).firstOrNull;
  return WatchSetInput(
    exerciseKind: kind,
    weightUnit: unit,
    weightKg: kind.hasWeight
        ? set.weightKg ?? previous?.weightKg ?? earlier?.weightKg
        : null,
    repetitions: kind.hasRepetitions
        ? set.repetitions ?? previous?.repetitions ?? earlier?.repetitions
        : null,
    measured: measured?.measured ?? notMeasured,
    previousText: previous == null
        ? null
        : previousSetText(watchPrevious(previous, kind), kind, unit),
    valuesChangedAtUtc: changedAt,
  );
}

bool _isMeasured(LoggedSet set) =>
    set.durationSeconds != null || set.distanceMeters != null;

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
