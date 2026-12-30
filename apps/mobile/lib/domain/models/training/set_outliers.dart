import 'training_statistics.dart';
import 'workout_model.dart';
import 'workout_rules.dart';

/// So viele andere Sätze braucht eine Übung, damit ein Satz geprüft wird.
const minOutlierComparisons = 8;

/// Ab diesem Vielfachen des Medians (bzw. diesem Bruchteil) fällt ein Wert
/// auf. Übliche Schwankungen reichen bis etwa zum 1,5-Fachen, eine fehlende
/// oder zusätzliche Ziffer ergibt etwa ein Zehntel oder Zehnfaches. Eine
/// Plausibilitätsregel, keine Trainingsempfehlung.
const outlierFactor = 3;

/// Mindestabstand zum Median in Wiederholungen bzw. kg.
const minOutlierRepetitions = 10;
const minOutlierWeightKg = 5.0;

/// Ein Satz, der stark vom Üblichen derselben Übung abweicht.
class SetOutlier {
  const SetOutlier({
    required this.workoutId,
    required this.startedAtUtc,
    required this.exerciseName,
    required this.set,
    required this.setLabel,
    this.usualRepetitions,
    this.usualWeightKg,
  });

  final String workoutId;
  final DateTime startedAtUtc;
  final String exerciseName;
  final LoggedSet set;

  /// Nummer des Satzes, „D“ bei Dropsätzen ([setLabels]).
  final String setLabel;

  /// Median der Wiederholungen, wenn sie auffällig sind.
  final double? usualRepetitions;

  /// Median des Gewichts, wenn es auffällig ist.
  final double? usualWeightKg;
}

/// Auffällige Sätze der Trainings, für die [checks] gilt, chronologisch.
/// Verglichen wird mit allen anderen erfassten Sätzen derselben Übung und Art
/// aus den gezählten Trainings in [history]; Aufwärmsätze zählen nie.
List<SetOutlier> findSetOutliers(
  Iterable<Workout> history, {
  required bool Function(Workout workout) checks,
}) {
  final counted = history.where(isCountedWorkout).toList()
    ..sort((a, b) {
      final byStart = a.startedAtUtc.compareTo(b.startedAtUtc);
      return byStart != 0 ? byStart : a.workoutId.compareTo(b.workoutId);
    });
  final usual = _usualValuesOf(counted);
  return [
    for (final workout in counted)
      if (checks(workout))
        for (final block in workout.exercises)
          if (usual[_keyOf(block)] case final values?)
            ..._outliersOf(workout, block, values),
  ];
}

/// Übliche Werte je Übung und Art aus den beendeten Trainings in [history],
/// für die Prüfung des laufenden Trainings. Einmal je Verlaufsstand anlegen.
class UsualSetValues {
  UsualSetValues.of(Iterable<Workout> history)
    : _values = _usualValuesOf(history.where(isCountedWorkout));

  final Map<_ExerciseKey, _UsualValues> _values;

  /// Auffällige erfasste Sätze des laufenden Trainings [active], nach
  /// derselben Regel wie [findSetOutliers]. Seine Sätze vergleichen sich nicht
  /// untereinander: Sonst ließe ein zweiter Tippfehler den ersten üblich
  /// wirken.
  List<SetOutlier> outliersOf(Workout active) => [
    for (final block in active.exercises)
      if (_values[_keyOf(block)] case final values?)
        ..._outliersOf(active, block, values, compared: false),
  ];
}

Map<_ExerciseKey, _UsualValues> _usualValuesOf(Iterable<Workout> workouts) {
  final usual = <_ExerciseKey, _UsualValues>{};
  for (final block in workouts.expand((workout) => workout.exercises)) {
    for (final set in _comparableSets(block)) {
      (usual[_keyOf(block)] ??= _UsualValues()).add(set);
    }
  }
  for (final values in usual.values) {
    values.sort();
  }
  return usual;
}

/// [workout] ohne die Sätze [setIds]; Übungen, Tag und Dauer bleiben.
Workout withoutSets(Workout workout, Set<String> setIds) => workout.copyWith(
  exercises: [
    for (final block in workout.exercises)
      block.copyWith(
        sets: [
          for (final set in block.sets)
            if (!setIds.contains(set.setId)) set,
        ],
      ),
  ],
);

typedef _ExerciseKey = (String exerciseId, ExerciseKind kind);

_ExerciseKey _keyOf(WorkoutBlock block) =>
    (block.sourceExerciseId, block.exerciseTypeSnapshot);

Iterable<LoggedSet> _comparableSets(WorkoutBlock block) {
  final kind = block.exerciseTypeSnapshot;
  if (!kind.hasRepetitions) return const [];
  return block.sets.where(
    (set) => set.setType != SetType.warmup && isSetRecorded(set, kind),
  );
}

/// Mit [compared] stecken die Sätze von [block] selbst in [usual]; jeder wird
/// dann ohne sich selbst verglichen.
Iterable<SetOutlier> _outliersOf(
  Workout workout,
  WorkoutBlock block,
  _UsualValues usual, {
  bool compared = true,
}) sync* {
  final labels = setLabels(block.sets);
  for (final set in _comparableSets(block)) {
    final repetitions = _unusualRepetitions(
      set,
      usual.repetitions,
      compared: compared,
    );
    final weight = _checksWeight(block.exerciseTypeSnapshot)
        ? _unusualWeight(set, usual.weights, compared: compared)
        : null;
    if (repetitions == null && weight == null) continue;
    yield SetOutlier(
      workoutId: workout.workoutId,
      startedAtUtc: workout.startedAtUtc,
      exerciseName: block.exerciseNameSnapshot,
      set: set,
      setLabel: labels[block.sets.indexOf(set)],
      usualRepetitions: repetitions,
      usualWeightKg: weight,
    );
  }
}

bool _checksWeight(ExerciseKind kind) =>
    kind == ExerciseKind.strength || kind == ExerciseKind.bodyweightLoaded;

/// Median der anderen Sätze, wenn die Wiederholungen auffällig hoch sind.
double? _unusualRepetitions(
  LoggedSet set,
  List<double> sorted, {
  required bool compared,
}) {
  final value = set.repetitions!.toDouble();
  final median = _medianOf(sorted, without: compared ? value : null);
  if (median == null) return null;
  return value >= outlierFactor * median &&
          value - median >= minOutlierRepetitions
      ? median
      : null;
}

/// Median der anderen Sätze, wenn das Gewicht auffällig hoch oder niedrig ist.
double? _unusualWeight(
  LoggedSet set,
  List<double> sorted, {
  required bool compared,
}) {
  final value = set.weightKg ?? 0;
  if (value <= 0) return null;
  final median = _medianOf(sorted, without: compared ? value : null);
  if (median == null) return null;
  final tooHigh = compareStatisticsValues(value, outlierFactor * median) >= 0;
  final tooLow =
      set.setType != SetType.dropset &&
      compareStatisticsValues(outlierFactor * value, median) <= 0;
  final farEnough =
      compareStatisticsValues((value - median).abs(), minOutlierWeightKg) >= 0;
  return (tooHigh || tooLow) && farEnough ? median : null;
}

/// Median von [sorted], ohne einmal [without]; null unter
/// [minOutlierComparisons] übrigen Werten.
double? _medianOf(List<double> sorted, {double? without}) {
  final skipped = without == null ? sorted.length : sorted.indexOf(without);
  final count = without == null ? sorted.length : sorted.length - 1;
  if (count < minOutlierComparisons) return null;
  double at(int index) => sorted[index < skipped ? index : index + 1];
  final middle = count ~/ 2;
  return count.isOdd ? at(middle) : (at(middle - 1) + at(middle)) / 2;
}

/// Werte aller Sätze einer Übung, nach [sort] aufsteigend.
class _UsualValues {
  final repetitions = <double>[];

  /// Nur Gewichte über 0.
  final weights = <double>[];

  void add(LoggedSet set) {
    repetitions.add(set.repetitions!.toDouble());
    if (set.weightKg case final weight? when weight > 0) weights.add(weight);
  }

  void sort() {
    repetitions.sort();
    weights.sort();
  }
}
