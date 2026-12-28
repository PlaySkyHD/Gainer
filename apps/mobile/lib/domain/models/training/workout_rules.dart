import 'cardio_block.dart';
import 'exercise_catalog_model.dart';
import 'training_plan_model.dart';
import 'workout_model.dart';
import 'workout_validation.dart';

/// Ein Satz gilt als erfasst, wenn die Pflichtwerte seines Übungstyps gesetzt
/// sind. Diese Regel gilt überall in der App; Server
/// (`TrainingStatistics.IsRecorded`) und Uhr (`GainerWatchSetDraft`) spiegeln
/// sie.
bool isSetRecorded(LoggedSet set, ExerciseKind kind) {
  final repetitions = set.repetitions;
  final hasRepetitions = repetitions != null && repetitions >= 1;
  final hasDuration = (set.durationSeconds ?? 0) >= 1;
  return switch (kind) {
    ExerciseKind.strength ||
    ExerciseKind.assisted => set.weightKg != null && hasRepetitions,
    ExerciseKind.bodyweightLoaded ||
    ExerciseKind.bodyweightOnly => hasRepetitions,
    ExerciseKind.duration || ExerciseKind.durationLoaded => hasDuration,
    ExerciseKind.carry =>
      set.weightKg != null && (hasDuration || (set.distanceMeters ?? 0) >= 1),
  };
}

/// Der Satz für eine Übung des Typs [kind]: Werte, die ihre Messart nicht
/// kennt, fallen weg, bei „auf Zeit“ auch das Gewicht. Nötig beim Tausch einer
/// Übung, sonst bliebe ein unsichtbarer Wert gespeichert.
LoggedSet setForKind(LoggedSet set, ExerciseKind kind) =>
    switch (kind.measure) {
      SetMeasure.repetitions => set.copyWithMeasured(notMeasured),
      SetMeasure.duration => withoutHiddenWeight(
        set.copyWith(repetitions: () => null, rir: () => null).copyWithMeasured(
          (durationSeconds: set.durationSeconds, distanceMeters: null),
        ),
        kind,
      ),
      SetMeasure.carry => set.copyWith(
        repetitions: () => null,
        rir: () => null,
      ),
    };

/// [set] ohne Gewicht, wenn die Übung nur auf Zeit läuft: Sie hat kein
/// Gewichtsfeld (Server: `TimedSets.WeightOf`).
LoggedSet withoutHiddenWeight(LoggedSet set, ExerciseKind kind) =>
    kind == ExerciseKind.duration ? set.copyWith(weightKg: () => null) : set;

/// Satzzeiten (#804): Ein vorhandener Satz, der im aktiven Training
/// vollständig wird, bekommt [now] sekundengenau als Satzzeit; ein Satz, der
/// unvollständig wird, verliert sie, in jedem Training. Neu angelegte Sätze
/// (etwa Aufwärmsätze aus dem Hinweis) und Sätze beendeter Trainings bekommen
/// keine; gleich bleibende vollständige Sätze behalten ihre. Bei getippten
/// Werten zählt der Zeitpunkt, zu dem die Werte den Satz vollständig machen,
/// nicht erst der Abschluss der Eingabe (#816): Die Tastatur kann in der Pause
/// offen bleiben.
Workout stampSetCompletionTimes(Workout before, Workout after, DateTime now) {
  final recordedBefore = <String, bool>{
    for (final block in before.exercises)
      for (final set in block.sets)
        set.setId: isSetRecorded(set, block.exerciseTypeSnapshot),
  };
  final utc = now.toUtc();
  final stamp = after.isActive
      ? DateTime.utc(
          utc.year,
          utc.month,
          utc.day,
          utc.hour,
          utc.minute,
          utc.second,
        )
      : null;
  var changed = false;
  final exercises = [
    for (final block in after.exercises)
      _stampedBlock(block, recordedBefore, stamp, () => changed = true),
  ];
  return changed ? after.copyWith(exercises: exercises) : after;
}

WorkoutBlock _stampedBlock(
  WorkoutBlock block,
  Map<String, bool> recordedBefore,
  DateTime? stamp,
  void Function() onChange,
) {
  final sets = [
    for (final set in block.sets)
      _stampedSet(
        set,
        recorded: isSetRecorded(set, block.exerciseTypeSnapshot),
        wasOpen: recordedBefore[set.setId] == false,
        stamp: stamp,
      ),
  ];
  if (listsEqual(sets, block.sets)) return block;
  onChange();
  return block.copyWith(sets: sets);
}

LoggedSet _stampedSet(
  LoggedSet set, {
  required bool recorded,
  required bool wasOpen,
  required DateTime? stamp,
}) {
  if (!recorded) {
    return set.completedAtUtc == null
        ? set
        : set.copyWith(completedAtUtc: () => null);
  }
  if (wasOpen && stamp != null) {
    return set.copyWith(completedAtUtc: () => stamp);
  }
  return set;
}

/// Ob der Satz als erfasst zählt. Ein Satz mit laufender Eingabe
/// ([pendingSetId]) ist schon vollständig gespeichert, gilt aber bis zum
/// Abschluss der Eingabe als offen (#816).
bool countsAsRecorded(
  LoggedSet set,
  ExerciseKind kind, {
  String? pendingSetId,
}) => set.setId != pendingSetId && isSetRecorded(set, kind);

/// Ob alle Sätze der Übung erfasst sind; [pendingSetId] wie bei
/// [countsAsRecorded].
bool isBlockComplete(WorkoutBlock block, {String? pendingSetId}) =>
    block.sets.isNotEmpty &&
    block.sets.every(
      (set) => countsAsRecorded(
        set,
        block.exerciseTypeSnapshot,
        pendingSetId: pendingSetId,
      ),
    );

/// Nächster offener Satz: in der ersten unvollständigen Übung der erste
/// nicht erfasste Satz, 1-basiert unter allen Sätzen der Übung. Null, wenn
/// alle Sätze erfasst sind oder es keine gibt. Ein Satz mit laufender
/// Eingabe ([pendingSetId]) bleibt offen, bis sie abgeschlossen ist.
({WorkoutBlock block, int position, int count})? nextOpenSet(
  Workout workout, {
  String? pendingSetId,
}) {
  for (final block in workout.exercises) {
    final open = block.sets.indexWhere(
      (set) => !countsAsRecorded(
        set,
        block.exerciseTypeSnapshot,
        pendingSetId: pendingSetId,
      ),
    );
    if (open >= 0) {
      return (block: block, position: open + 1, count: block.sets.length);
    }
  }
  return null;
}

/// Übung ([WorkoutBlock.workoutExerciseId]) des zuletzt erledigten Satzes:
/// der Satz mit der jüngsten Satzzeit, ohne Satzzeiten der letzte erfasste in
/// Trainingsreihenfolge. Null, wenn noch kein Satz als erfasst zählt;
/// [pendingSetId] wie bei [countsAsRecorded].
String? lastRecordedBlockId(Workout workout, {String? pendingSetId}) {
  String? latestBlockId;
  DateTime? latestAt;
  String? lastInOrder;
  for (final block in workout.exercises) {
    for (final set in block.sets) {
      if (!countsAsRecorded(
        set,
        block.exerciseTypeSnapshot,
        pendingSetId: pendingSetId,
      )) {
        continue;
      }
      lastInOrder = block.workoutExerciseId;
      final at = set.completedAtUtc;
      if (at != null && (latestAt == null || !at.isBefore(latestAt))) {
        latestAt = at;
        latestBlockId = block.workoutExerciseId;
      }
    }
  }
  return latestBlockId ?? lastInOrder;
}

/// Normale Sätze werden fortlaufend nummeriert, Aufwärmsätze tragen „W“, Dropsätze „D“.
List<String> setLabels(List<LoggedSet> sets) {
  final labels = <String>[];
  var number = 0;
  for (final set in sets) {
    labels.add(switch (set.setType) {
      SetType.warmup => 'W',
      SetType.dropset => 'D',
      SetType.normal => '${++number}',
    });
  }
  return labels;
}

class SupersetGroup {
  const SupersetGroup({required this.supersetId, required this.blockIndexes});

  /// `null` für einzelne Blöcke ohne Superset.
  final String? supersetId;
  final List<int> blockIndexes;

  bool get isSuperset => supersetId != null && blockIndexes.length > 1;

  /// Buchstabe A–Z innerhalb eines Supersets; `null` außerhalb davon.
  String? labelAt(int position) {
    if (!isSuperset || position < 0 || position >= 26) return null;
    return String.fromCharCode(0x41 + position);
  }
}

/// Nur unmittelbar benachbarte Blöcke mit gleicher, nicht leerer Superset-ID
/// bilden eine Gruppe; jeder übrige Block ist eine eigene Gruppe.
List<SupersetGroup> supersetGroups(List<WorkoutBlock> blocks) {
  final groups = <SupersetGroup>[];
  var start = 0;
  while (start < blocks.length) {
    final id = _nonEmpty(blocks[start].supersetId);
    var end = start + 1;
    if (id != null) {
      while (end < blocks.length && blocks[end].supersetId == id) {
        end++;
      }
    }
    groups.add(
      SupersetGroup(
        supersetId: id,
        blockIndexes: [for (var i = start; i < end; i++) i],
      ),
    );
    start = end;
  }
  return groups;
}

class MissingValueSet {
  const MissingValueSet({
    required this.blockIndex,
    required this.setIndex,
    required this.workoutExerciseId,
    required this.setId,
  });

  final int blockIndex;
  final int setIndex;
  final String workoutExerciseId;
  final String setId;
}

/// Alle Sätze, denen Pflichtwerte für ihren Übungstyp fehlen.
List<MissingValueSet> missingValueSets(Workout workout) {
  final missing = <MissingValueSet>[];
  for (var b = 0; b < workout.exercises.length; b++) {
    final block = workout.exercises[b];
    for (var s = 0; s < block.sets.length; s++) {
      final set = block.sets[s];
      if (!isSetRecorded(set, block.exerciseTypeSnapshot)) {
        missing.add(
          MissingValueSet(
            blockIndex: b,
            setIndex: s,
            workoutExerciseId: block.workoutExerciseId,
            setId: set.setId,
          ),
        );
      }
    }
  }
  return missing;
}

/// Startet ein Training aus einem Plan: Aufwärmsätze zuerst, dann Arbeitssätze, alle ohne Werte.
Workout workoutFromPlan(
  TrainingPlanModel plan,
  List<CatalogExercise> catalog,
  IdFactory ids,
  DateTime now,
) {
  final workoutId = ids();
  final blocks = <WorkoutBlock>[];
  for (final entry in plan.entries) {
    final exercise = _exerciseById(catalog, entry.exerciseId);
    blocks.add(
      WorkoutBlock(
        workoutExerciseId: ids(),
        sourceExerciseId: exercise.id,
        exerciseNameSnapshot: exercise.name,
        exerciseTypeSnapshot: exercise.exerciseType,
        notes: entry.notes,
        supersetId: entry.supersetId,
        sets: [
          for (var i = 0; i < entry.warmupSets; i++)
            LoggedSet(setId: ids(), setType: SetType.warmup),
          for (var i = 0; i < entry.workingSets; i++)
            LoggedSet(setId: ids(), setType: SetType.normal),
        ],
      ),
    );
  }
  final workout = Workout(
    workoutId: workoutId,
    title: plan.name,
    notes: plan.notes,
    startedAtUtc: _roundToSecond(now),
    previousValueSource: plan.previousValueSource,
    sourcePlanId: plan.planId,
    exercises: blocks,
    cardioBlocks: [
      for (final block in plan.cardioBlocks)
        WorkoutCardioBlock.fromPlan(block, ids()),
    ],
  );
  validateWorkout(workout);
  return workout;
}

/// Wiederholt ein Training: Struktur und Satztypen bleiben, Satzwerte fallen
/// weg. Der Übungstyp kommt aus [catalog], damit eine Übung, die inzwischen auf
/// Zeit läuft, keine Wiederholungen mehr verlangt (#1189); fehlt sie dort, gilt
/// der Typ aus [source].
Workout workoutFromRepeat(
  Workout source,
  List<CatalogExercise> catalog,
  IdFactory ids,
  DateTime now,
  PreviousValueSource previousValueSource,
) {
  final workoutId = ids();
  final newSupersetIds = <String, String>{};
  final kinds = {
    for (final exercise in catalog) exercise.id: exercise.exerciseType,
  };
  final blocks = [
    for (final block in source.exercises)
      WorkoutBlock(
        workoutExerciseId: ids(),
        sourceExerciseId: block.sourceExerciseId,
        exerciseNameSnapshot: block.exerciseNameSnapshot,
        exerciseTypeSnapshot:
            kinds[block.sourceExerciseId] ?? block.exerciseTypeSnapshot,
        notes: block.notes,
        supersetId: _freshSupersetId(block.supersetId, newSupersetIds, ids),
        sets: [
          for (final set in block.sets)
            LoggedSet(setId: ids(), setType: set.setType),
        ],
      ),
  ];
  return Workout(
    workoutId: workoutId,
    title: source.title,
    startedAtUtc: _roundToSecond(now),
    previousValueSource: previousValueSource,
    sourceWorkoutId: source.workoutId,
    exercises: blocks,
  );
}

Workout emptyWorkout(IdFactory ids, DateTime now, String title) => Workout(
  workoutId: ids(),
  title: title,
  startedAtUtc: _roundToSecond(now),
  previousValueSource: PreviousValueSource.exercise,
);

class PlanFromWorkout {
  const PlanFromWorkout({required this.plan, this.existingPlan});

  final TrainingPlanModel plan;

  /// Nicht archivierter Plan mit gleichem Namen (ohne Groß-/Kleinschreibung).
  /// Die UI fragt dann, ob er überschrieben oder ein neuer Plan angelegt wird.
  final TrainingPlanModel? existingPlan;
}

/// Speichert ein Training als Plan. Blöcke ohne Sätze werden übersprungen,
/// weil ein Planeintrag mindestens einen Satz braucht.
PlanFromWorkout planFromWorkout(
  Workout workout,
  List<TrainingPlanModel> existingPlans,
  IdFactory ids,
) {
  final entries = <PlanEntry>[];
  for (final block in workout.exercises) {
    if (block.sets.isEmpty) continue;
    final warmupSets = block.sets
        .where((set) => set.setType == SetType.warmup)
        .length;
    entries.add(
      PlanEntry(
        entryId: ids(),
        exerciseId: block.sourceExerciseId,
        warmupSets: warmupSets,
        workingSets: block.sets.length - warmupSets,
        notes: block.notes,
        supersetId: block.supersetId,
      ),
    );
  }

  final nameKey = workout.title.trim().toLowerCase();
  TrainingPlanModel? existing;
  var nextSortOrder = 0;
  for (final plan in existingPlans) {
    if (!plan.isArchived &&
        existing == null &&
        plan.name.trim().toLowerCase() == nameKey) {
      existing = plan;
    }
    if (plan.sortOrder >= nextSortOrder) nextSortOrder = plan.sortOrder + 1;
  }

  return PlanFromWorkout(
    plan: TrainingPlanModel(
      planId: ids(),
      name: workout.title,
      notes: workout.notes,
      previousValueSource: workout.previousValueSource,
      entries: entries,
      sortOrder: nextSortOrder,
      cardioBlocks: [
        for (final block in workout.cardioBlocks) block.toPlan(ids()),
      ],
    ),
    existingPlan: existing,
  );
}

/// [plan] mit den Wiederholungszielen aus [previous], das er überschreibt:
/// Ein Training kennt keine Ziele, sie gingen sonst still verloren.
TrainingPlanModel withRepetitionTargetsOf(
  TrainingPlanModel previous,
  TrainingPlanModel plan,
) => plan.copyWith(
  entries: [
    for (final entry in plan.entries)
      entry.copyWith(
        repetitionTarget: () =>
            planRepetitionTarget(previous, entry.exerciseId),
      ),
  ],
);

CatalogExercise _exerciseById(List<CatalogExercise> catalog, String id) {
  for (final exercise in catalog) {
    if (exercise.id == id) return exercise;
  }
  throw const WorkoutValidationException({
    'exerciseId': 'Die Übung ist nicht im Katalog vorhanden.',
  });
}

String? _freshSupersetId(
  String? supersetId,
  Map<String, String> newIds,
  IdFactory ids,
) {
  final id = _nonEmpty(supersetId);
  if (id == null) return null;
  return newIds.putIfAbsent(id, ids);
}

String? _nonEmpty(String? value) =>
    value == null || value.isEmpty ? null : value;

/// Sekundengenau in UTC, damit die Startzeit in JSON und Sync stabil ist.
DateTime _roundToSecond(DateTime now) {
  final utc = now.toUtc();
  return DateTime.utc(
    utc.year,
    utc.month,
    utc.day,
    utc.hour,
    utc.minute,
    utc.second,
  );
}
