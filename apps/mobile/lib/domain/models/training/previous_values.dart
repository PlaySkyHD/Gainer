import 'timed_sets.dart';
import 'workout_input.dart';
import 'workout_model.dart';
import 'workout_rules.dart';

/// Ermittelt die Vorwert-Sätze je Block des aktuellen Trainings.
///
/// [history] muss ausschließlich die Trainings des angemeldeten Kontos enthalten;
/// diese Funktion kennt keine Nutzer und prüft keine Eigentümerschaft.
///
/// Ergebnis: je Block-`workoutExerciseId` ein Eintrag je aktuellem Satz,
/// `null` wo kein Vorwert existiert. Zugeordnet wird die Position innerhalb
/// desselben Satztyps: der zweite Arbeitssatz erhält den zweiten Arbeitssatz der
/// Quelle, auch wenn davor unterschiedlich viele Aufwärmsätze stehen.
Map<String, List<LoggedSet?>> previousValuesFor(
  Workout current,
  List<Workout> history,
) {
  final candidates =
      history
          .where(
            (workout) =>
                workout.deletedAtUtc == null &&
                workout.startedAtUtc.isBefore(current.startedAtUtc),
          )
          .toList()
        ..sort((a, b) => b.startedAtUtc.compareTo(a.startedAtUtc));

  final occurrences = <String, int>{};
  final result = <String, List<LoggedSet?>>{};
  for (final block in current.exercises) {
    final occurrence = occurrences.update(
      block.sourceExerciseId,
      (count) => count + 1,
      ifAbsent: () => 0,
    );
    final source = _sourceBlock(current, candidates, block, occurrence);
    result[block.workoutExerciseId] = _matchBySetType(block, source);
  }
  return result;
}

List<LoggedSet?> _matchBySetType(WorkoutBlock target, WorkoutBlock? source) {
  final sets = target.sets;
  if (source == null) return List<LoggedSet?>.filled(sets.length, null);
  final sourceByType = <SetType, List<LoggedSet>>{};
  for (final set in source.sets) {
    sourceByType.putIfAbsent(set.setType, () => []).add(set);
  }
  final seen = <SetType, int>{};
  return [
    for (final set in sets)
      () {
        final index = seen.update(
          set.setType,
          (count) => count + 1,
          ifAbsent: () => 0,
        );
        final candidates = sourceByType[set.setType];
        return candidates != null && index < candidates.length
            ? withoutHiddenWeight(
                candidates[index],
                target.exerciseTypeSnapshot,
              )
            : null;
      }(),
  ];
}

/// Füllt nur leere Wertfelder (nicht RIR) aus dem Vorwert derselben
/// Position. Ohne Vorwert bleibt ein Feld leer; es wird nie 0 eingesetzt.
Workout applyPreviousValues(
  Workout workout,
  Map<String, List<LoggedSet?>> previous,
) => workout.copyWith(
  exercises: [
    for (final block in workout.exercises)
      block.copyWith(
        sets: [
          for (var i = 0; i < block.sets.length; i++)
            withPreviousValues(
              block.sets[i],
              _at(previous[block.workoutExerciseId], i),
            ),
        ],
      ),
  ],
);

/// [set] mit den Werten von [previous] in leeren Feldern. Dauer und Strecke
/// füllt nur ein Satz ohne beide: Wer beim Tragen die Zeit misst, bekommt nicht
/// die Strecke vom letzten Mal dazu.
LoggedSet withPreviousValues(LoggedSet set, LoggedSet? previous) {
  if (previous == null) return set;
  final measured = set.durationSeconds != null || set.distanceMeters != null;
  final source = measured ? set : previous;
  return set.copyWithValues((
    weightKg: set.weightKg ?? previous.weightKg,
    repetitions: set.repetitions ?? previous.repetitions,
    durationSeconds: source.durationSeconds,
    distanceMeters: source.distanceMeters,
  ));
}

LoggedSet? _at(List<LoggedSet?>? sets, int index) =>
    sets == null || index >= sets.length ? null : sets[index];

WorkoutBlock? _sourceBlock(
  Workout current,
  List<Workout> candidates,
  WorkoutBlock target,
  int occurrence,
) {
  if (current.previousValueSource == PreviousValueSource.workout) {
    final sourceId = current.sourceWorkoutId;
    final source = _firstWhereOrNull(
      candidates,
      (workout) => workout.workoutId == sourceId,
    );
    final block = source == null
        ? null
        : _pickBlock(source, target, occurrence);
    if (block != null) return block;
  }
  if (current.previousValueSource == PreviousValueSource.plan) {
    final planId = current.sourcePlanId;
    if (planId != null) {
      final block = _latestBlock(
        candidates,
        target,
        occurrence,
        (workout) => workout.sourcePlanId == planId,
      );
      if (block != null) return block;
    }
  }
  return _latestBlock(candidates, target, occurrence, (_) => true);
}

WorkoutBlock? _latestBlock(
  List<Workout> candidates,
  WorkoutBlock target,
  int occurrence,
  bool Function(Workout workout) matches,
) {
  for (final workout in candidates) {
    if (!matches(workout)) continue;
    final block = _pickBlock(workout, target, occurrence);
    if (block != null) return block;
  }
  return null;
}

/// Das n-te Vorkommen trifft den n-ten geeigneten Block, sonst den ersten.
/// Geeignet sind nur Blöcke derselben Messart: Wiederholungen sind kein Vorwert
/// für eine Übung auf Zeit (#1189).
WorkoutBlock? _pickBlock(Workout workout, WorkoutBlock target, int occurrence) {
  final eligible = [
    for (final block in workout.exercises)
      if (block.sourceExerciseId == target.sourceExerciseId &&
          block.exerciseTypeSnapshot.measure ==
              target.exerciseTypeSnapshot.measure &&
          _hasRecordedSet(block))
        block,
  ];
  if (eligible.isEmpty) return null;
  return occurrence < eligible.length ? eligible[occurrence] : eligible.first;
}

/// Geeignet ist ein Block mit mindestens einem erfassten Satz. Bei Kraftübungen
/// genügen Wiederholungen größer 0, damit ein Gewicht ohne Wiederholungen nicht
/// als Vorwert gilt.
bool _hasRecordedSet(WorkoutBlock block) {
  if (block.exerciseTypeSnapshot == ExerciseKind.strength) {
    return block.sets.any((set) => (set.repetitions ?? 0) > 0);
  }
  return block.sets.any(
    (set) => isSetRecorded(set, block.exerciseTypeSnapshot),
  );
}

Workout? _firstWhereOrNull(
  List<Workout> workouts,
  bool Function(Workout workout) matches,
) {
  for (final workout in workouts) {
    if (matches(workout)) return workout;
  }
  return null;
}

/// Zielwerte aus dem Vorwert für Live-Aktivität und Uhr: „80 kg × 8“, „80 kg“,
/// „8 Wdh.“, auf Zeit oder Strecke „45 s“ bzw. „32 kg · 40 m“; null ohne Werte.
String? targetSetText(LoggedSet previous, ExerciseKind kind, WeightUnit unit) {
  if (!kind.hasRepetitions) return timedSetText(previous, kind, unit);
  final weight = previous.weightKg == null
      ? null
      : '${formatWeight(previous.weightKg!, unit)} ${unit.label}';
  final reps = previous.repetitions;
  if (weight != null && reps != null) return '$weight × $reps';
  return weight ?? (reps == null ? null : '$reps Wdh.');
}

/// Werte vom letzten Mal für „zuletzt 95 × 8“: Gewicht ohne Einheit und
/// Wiederholungen wie die Felder; ohne Gewicht „8 Wdh.“, ohne
/// Wiederholungen „95 kg“. Auf Zeit oder Strecke „45 s“ bzw. „32 kg · 40 m“.
/// Ohne Vorwert null.
String? previousSetText(
  LoggedSet? previous,
  ExerciseKind kind,
  WeightUnit unit,
) {
  if (previous == null) return null;
  if (!kind.hasRepetitions) return timedSetText(previous, kind, unit);
  final weight = kind.hasWeight ? previous.weightKg : null;
  final repetitions = previous.repetitions;
  return switch ((weight, repetitions)) {
    (final kg?, final reps?) => '${formatWeight(kg, unit)} × $reps',
    (null, final reps?) => '$reps Wdh.',
    (final kg?, null) => '${formatWeight(kg, unit)} ${unit.label}',
    (null, null) => null,
  };
}
