import 'dart:math' as math;

import 'exercise_catalog_model.dart';
import 'training_plan_model.dart';
import 'training_schedule.dart';
import 'training_statistics.dart' show roundToTwoDecimals;
import 'workout_input.dart';
import 'workout_model.dart';
import 'workout_rules.dart';
import 'workout_validation.dart';

/// Wert eines Satzes, den der Screenshot-Import prüft.
enum ImportedValue { weight, repetitions, duration, distance }

/// Ein Satz aus einem Screenshot. Die Werte stehen in kg und so, wie das Bild
/// sie zeigt; was nicht zur Übungsart passt, entfällt erst beim Übernehmen.
class ImportedSet {
  const ImportedSet({
    required this.type,
    required this.values,
    this.hasUnreadableWeight = false,
  });

  /// [weight] steht in [unit] und wird auf zwei Stellen in kg umgerechnet.
  /// Ohne lesbare Einheit bleibt es leer: 225 könnten kg oder lbs sein.
  factory ImportedSet.read({
    required SetType type,
    double? weight,
    WeightUnit? unit,
    int? repetitions,
    int? durationSeconds,
  }) => ImportedSet(
    type: type,
    values: (
      weightKg: weight == null || unit == null
          ? null
          : roundToTwoDecimals(unit.toKg(weight)),
      repetitions: (repetitions ?? 0) >= 1 ? repetitions : null,
      durationSeconds: durationSeconds,
      distanceMeters: null,
    ),
    hasUnreadableWeight: weight != null && unit == null,
  );

  final SetType type;
  final SetValues values;

  /// Das Bild zeigt ein Gewicht ohne lesbare Einheit. Es fehlt dann auch bei
  /// Übungen, die ohne Gewicht auskommen, bis der Nutzer eines einträgt.
  final bool hasUnreadableWeight;

  bool get isWarmup => type == SetType.warmup;

  bool get hasValue =>
      values.weightKg != null ||
      values.repetitions != null ||
      values.durationSeconds != null ||
      values.distanceMeters != null;

  ImportedSet withValues(SetValues values) => ImportedSet(
    type: type,
    values: values,
    hasUnreadableWeight: hasUnreadableWeight,
  );

  /// Der Satz, wie ihn ein Training mit dieser Übungsart speichert.
  LoggedSet toLoggedSet(String setId, ExerciseKind kind) {
    final set = setForKind(
      LoggedSet.withValues(setId: setId, setType: type, values: values),
      kind,
    );
    return kind.hasWeight ? set : set.copyWith(weightKg: () => null);
  }

  bool isComplete(ExerciseKind kind) =>
      !_lacksShownWeight(kind) && isSetRecorded(toLoggedSet('', kind), kind);

  bool _lacksShownWeight(ExerciseKind kind) =>
      hasUnreadableWeight && kind.hasWeight && values.weightKg == null;

  /// Pflichtwerte der Übungsart, die im Bild fehlen. Tragen braucht Zeit oder
  /// Strecke; Screenshots zeigen dort die Zeit.
  Set<ImportedValue> missing(ExerciseKind kind) {
    if (isComplete(kind)) return const {};
    final needsWeight = switch (kind) {
      ExerciseKind.strength ||
      ExerciseKind.assisted ||
      ExerciseKind.carry => true,
      _ => _lacksShownWeight(kind),
    };
    final hasTime =
        values.durationSeconds != null ||
        (kind == ExerciseKind.carry && values.distanceMeters != null);
    return {
      if (needsWeight && values.weightKg == null) ImportedValue.weight,
      if (kind.hasRepetitions && values.repetitions == null)
        ImportedValue.repetitions,
      if (!kind.hasRepetitions && !hasTime) ImportedValue.duration,
    };
  }
}

/// Eine Übung eines gelesenen Plans.
class ImportedExercise {
  ImportedExercise({
    required this.nameInImage,
    this.catalogId,
    this.exercise,
    this.supersetGroup,
    this.plannedSets,
    List<ImportedSet> sets = const [],
  }) : sets = List.unmodifiable(sets);

  final String nameInImage;

  /// Zuordnung des Servers; gilt erst, wenn die App die Übung kennt.
  final String? catalogId;

  /// Zugeordnete Übung; `null`, solange sie offen ist. Eine neue eigene Übung
  /// entsteht erst mit der Übernahme.
  final CatalogExercise? exercise;

  /// Benachbarte Übungen mit derselben Zahl bilden einen Supersatz.
  final int? supersetGroup;
  final int? plannedSets;
  final List<ImportedSet> sets;

  bool get isOpen => exercise == null;

  /// Name im Bild, wenn er von der zugeordneten Übung abweicht.
  String? get differingName =>
      nameInImage.isEmpty ||
          exercise == null ||
          _sameName(exercise!.name, nameInImage)
      ? null
      : nameInImage;

  /// Aufwärmsätze des Plans.
  int get warmupSets =>
      math.min(sets.where((set) => set.isWarmup).length, _maxWarmupSets);

  /// Arbeitssätze des Plans: wie im Plan gezeigt, sonst wie trainiert, sonst 3.
  int get workingSets {
    final trained = sets.where((set) => !set.isWarmup).length;
    final shown = plannedSets ?? (trained > 0 ? trained : 3);
    return shown.clamp(1, _maxSets - warmupSets);
  }

  /// Zahl der fehlenden Pflichtwerte im letzten Training.
  int get missingValues => exercise == null
      ? 0
      : sets.fold(
          0,
          (sum, set) => sum + set.missing(exercise!.exerciseType).length,
        );

  bool get hasCompleteSet =>
      exercise != null &&
      sets.any((set) => set.isComplete(exercise!.exerciseType));

  /// Kann noch einen vollständigen Satz haben: Solange die Übung offen ist,
  /// entscheidet erst ihre Art, welche Werte Pflicht sind.
  bool get mayHaveCompleteSet =>
      hasCompleteSet || (isOpen && sets.any((set) => set.hasValue));

  ImportedExercise withExercise(CatalogExercise? exercise) =>
      _copy(exercise: () => exercise);

  ImportedExercise withSets(List<ImportedSet> sets) => _copy(sets: sets);

  ImportedExercise _copy({
    CatalogExercise? Function()? exercise,
    List<ImportedSet>? sets,
  }) => ImportedExercise(
    nameInImage: nameInImage,
    catalogId: catalogId,
    exercise: exercise == null ? this.exercise : exercise(),
    supersetGroup: supersetGroup,
    plannedSets: plannedSets,
    sets: sets ?? this.sets,
  );
}

const _maxWarmupSets = 20;
const _maxSets = 50;

/// Vorgabe, weil Screenshots Beginn und Dauer selten zeigen; 60 Minuten wie
/// das MCP-Tool `log_workout`.
const importedStartMinute = 12 * 60;
const importedDurationMinutes = 60;

/// Tag, Beginn und Dauer des letzten Trainings eines Plans.
class ImportedWorkoutTime {
  const ImportedWorkoutTime({
    required this.day,
    this.startMinute = importedStartMinute,
    this.durationMinutes = importedDurationMinutes,
    this.startChosen = false,
  });

  /// Vorgabe für [day]: Beginn 12:00. Läge das Ende noch in der Zukunft,
  /// beginnt das Training um jetzt minus Dauer.
  factory ImportedWorkoutTime.suggest(
    LocalDay day,
    DateTime now, {
    int durationMinutes = importedDurationMinutes,
  }) {
    final noon = ImportedWorkoutTime(
      day: day,
      durationMinutes: durationMinutes,
    );
    if (noon.isOver(now)) return noon;
    final start = now.toLocal().subtract(Duration(minutes: durationMinutes));
    return ImportedWorkoutTime(
      day: day,
      startMinute: LocalDay.of(start) == day
          ? start.hour * 60 + start.minute
          : 0,
      durationMinutes: durationMinutes,
    );
  }

  final LocalDay day;
  final int startMinute;
  final int durationMinutes;

  /// Der Nutzer hat den Beginn selbst gewählt; ein anderes Datum ändert ihn
  /// nicht mehr.
  final bool startChosen;

  DateTime get startedAt =>
      DateTime(day.year, day.month, day.day, 0, startMinute);

  DateTime get endedAt => startedAt.add(Duration(minutes: durationMinutes));

  bool isOver(DateTime now) => !endedAt.isAfter(now);
}

/// Ein gelesener Plan mit seinem letzten Training.
class ImportedPlan {
  ImportedPlan({
    required this.id,
    required this.name,
    this.time,
    this.includesWorkout = true,
    List<ImportedExercise> exercises = const [],
  }) : exercises = List.unmodifiable(exercises);

  /// Stelle im gelesenen Entwurf; bleibt beim Entfernen anderer Pläne gleich.
  final int id;
  final String name;

  /// `null`, solange das Datum fehlt.
  final ImportedWorkoutTime? time;

  /// Der Nutzer übernimmt das letzte Training mit.
  final bool includesWorkout;
  final List<ImportedExercise> exercises;

  /// Die Bilder zeigen Sätze eines Trainings.
  bool get showsWorkout =>
      exercises.any((exercise) => exercise.sets.isNotEmpty);

  /// Aus den Sätzen soll ein Training werden. Ohne vollständigen Satz
  /// entsteht keines, dann braucht es auch kein Datum.
  bool get addsWorkout =>
      includesWorkout &&
      exercises.any((exercise) => exercise.mayHaveCompleteSet);

  bool get needsDate => addsWorkout && time == null;

  bool get needsName => name.trim().isEmpty;

  /// Länger, als Gainer Plannamen speichert.
  bool get isNameTooLong => name.trim().length > maxPlanNameLength;

  int get openExercises =>
      exercises.where((exercise) => exercise.isOpen).length;

  /// Buchstabe der Übung in ihrem Supersatz wie im Planeditor, sonst `null`.
  String? supersetLetter(int index) {
    final runs = _supersets(exercises);
    if (runs[index] == null) return null;
    var position = 0;
    while (index - position > 0 && runs[index - position - 1] == runs[index]) {
      position++;
    }
    return String.fromCharCode('A'.codeUnitAt(0) + math.min(position, 25));
  }

  ImportedPlan copyWith({
    String? name,
    ImportedWorkoutTime? Function()? time,
    bool? includesWorkout,
    List<ImportedExercise>? exercises,
  }) => ImportedPlan(
    id: id,
    name: name ?? this.name,
    time: time == null ? this.time : time(),
    includesWorkout: includesWorkout ?? this.includesWorkout,
    exercises: exercises ?? this.exercises,
  );

  TrainingPlanModel _toPlan(IdFactory newId) {
    final supersets = _supersetIds(exercises, newId);
    return TrainingPlanModel(
      planId: newId(),
      name: name.trim(),
      // Ein jüngeres Training mit derselben Übung aus einem anderen Plan soll
      // die übernommenen Werte nicht verdecken.
      previousValueSource: addsWorkout
          ? PreviousValueSource.plan
          : PreviousValueSource.exercise,
      entries: [
        for (final (index, item) in exercises.indexed)
          PlanEntry(
            entryId: newId(),
            exerciseId: item.exercise!.id,
            warmupSets: item.warmupSets,
            workingSets: item.workingSets,
            supersetId: supersets[index],
          ),
      ],
    );
  }

  /// Das beendete Training mit allen vollständigen Sätzen. Satzzeiten gibt es
  /// nicht, weil die Bilder keine zeigen.
  Workout? _toWorkout(TrainingPlanModel plan, IdFactory newId) {
    final when = time;
    if (!addsWorkout || when == null) return null;
    final trained = [
      for (final item in exercises)
        if (item.hasCompleteSet) item,
    ];
    final supersets = _supersetIds(trained, newId);
    return Workout(
      workoutId: newId(),
      title: plan.name,
      startedAtUtc: when.startedAt.toUtc(),
      endedAtUtc: when.endedAt.toUtc(),
      previousValueSource: plan.previousValueSource,
      sourcePlanId: plan.planId,
      exercises: [
        for (final (index, item) in trained.indexed)
          WorkoutBlock(
            workoutExerciseId: newId(),
            sourceExerciseId: item.exercise!.id,
            exerciseNameSnapshot: item.exercise!.name,
            exerciseTypeSnapshot: item.exercise!.exerciseType,
            supersetId: supersets[index],
            sets: [
              for (final set in item.sets)
                if (set.isComplete(item.exercise!.exerciseType))
                  set.toLoggedSet(newId(), item.exercise!.exerciseType),
            ],
          ),
      ],
    );
  }
}

/// Nummer der Supersatz-Gruppe je Übung; `null` ohne Nachbarn derselben Gruppe.
List<int?> _supersets(List<ImportedExercise> exercises) {
  final runs = List<int?>.filled(exercises.length, null);
  var start = 0;
  for (var end = 1; end <= exercises.length; end++) {
    final group = exercises[start].supersetGroup;
    if (end < exercises.length && exercises[end].supersetGroup == group) {
      continue;
    }
    if (group != null && end - start > 1) runs.fillRange(start, end, start);
    start = end;
  }
  return runs;
}

List<String?> _supersetIds(List<ImportedExercise> exercises, IdFactory newId) {
  final ids = <int, String>{};
  return [
    for (final run in _supersets(exercises))
      run == null ? null : ids.putIfAbsent(run, newId),
  ];
}

/// Was die Übernahme speichert: alles oder nichts.
typedef TrainingImport = ({
  List<CatalogExercise> customExercises,
  List<TrainingPlanModel> plans,
  List<Workout> workouts,
});

/// Entwurf aus Screenshots. Er liegt nur im Speicher, bis der Nutzer ihn
/// übernimmt.
class TrainingImportDraft {
  TrainingImportDraft({
    required List<ImportedPlan> plans,
    List<int> unassignedImages = const [],
  }) : plans = List.unmodifiable(plans),
       unassignedImages = List.unmodifiable(unassignedImages);

  final List<ImportedPlan> plans;

  /// Nummern der Bilder, ab 1, die zu keinem Plan gehören.
  final List<int> unassignedImages;

  int get openExercises =>
      plans.fold(0, (sum, plan) => sum + plan.openExercises);

  int get openDates => plans.where((plan) => plan.needsDate).length;

  int get openNames =>
      plans.where((plan) => plan.needsName || plan.isNameTooLong).length;

  bool get canImport => plans.isNotEmpty && openPoints == null;

  /// „1 Übung, 1 Datum“; `null`, wenn nichts mehr offen ist.
  String? get openPoints {
    final points = [
      _count(openExercises, 'Übung', 'Übungen'),
      _count(openDates, 'Datum', 'Daten'),
      _count(openNames, 'Planname', 'Plannamen'),
    ].nonNulls;
    return points.isEmpty ? null : points.join(', ');
  }

  static String? _count(int count, String one, String many) => switch (count) {
    0 => null,
    1 => '1 $one',
    _ => '$count $many',
  };

  /// Ordnet Übungen mit [exercises] zu: erst die Übung des Katalogs, sonst
  /// eine eigene mit demselben Namen. Ein Training, das bei [now] noch nicht
  /// vorbei sein kann, verliert sein Datum.
  TrainingImportDraft resolve(List<CatalogExercise> exercises, DateTime now) {
    final byId = {for (final exercise in exercises) exercise.id: exercise};
    CatalogExercise? match(ImportedExercise item) =>
        byId[item.catalogId] ??
        exercises
            .where(
              (exercise) =>
                  !exercise.isBase &&
                  _sameName(exercise.name, item.nameInImage),
            )
            .firstOrNull;
    ImportedWorkoutTime? time(ImportedWorkoutTime? read) {
      if (read == null) return null;
      final suggested = ImportedWorkoutTime.suggest(read.day, now);
      return suggested.isOver(now) ? suggested : null;
    }

    return _withPlans([
      for (final plan in plans)
        plan.copyWith(
          name: plan.needsName ? 'Plan ${plan.id + 1}' : null,
          time: () => time(plan.time),
          exercises: [
            for (final item in plan.exercises)
              item.isOpen ? item.withExercise(match(item)) : item,
          ],
        ),
    ]);
  }

  ImportedPlan plan(int id) => plans.firstWhere((plan) => plan.id == id);

  TrainingImportDraft withPlan(ImportedPlan changed) => _withPlans([
    for (final plan in plans) plan.id == changed.id ? changed : plan,
  ]);

  TrainingImportDraft withoutPlan(int id) => _withPlans([
    for (final plan in plans)
      if (plan.id != id) plan,
  ]);

  /// Ordnet eine Übung zu. Andere offene mit demselben Namen im Bild bekommen
  /// dieselbe, damit eine eigene Übung nur einmal entsteht.
  TrainingImportDraft assign(int planId, int index, CatalogExercise exercise) {
    final target = plan(planId).exercises[index];
    return _withPlans([
      for (final plan in plans)
        plan.copyWith(
          exercises: [
            for (final (position, item) in plan.exercises.indexed)
              (plan.id == planId && position == index) ||
                      (target.isOpen &&
                          item.isOpen &&
                          _sameName(item.nameInImage, target.nameInImage))
                  ? item.withExercise(exercise)
                  : item,
          ],
        ),
    ]);
  }

  TrainingImportDraft withSets(int planId, int index, List<ImportedSet> sets) {
    final changed = plan(planId);
    return withPlan(
      changed.copyWith(
        exercises: [
          for (final (position, item) in changed.exercises.indexed)
            position == index ? item.withSets(sets) : item,
        ],
      ),
    );
  }

  /// Ohne seine letzte Übung entfällt auch der Plan.
  TrainingImportDraft withoutExercise(int planId, int index) {
    final changed = plan(planId);
    if (changed.exercises.length == 1) return withoutPlan(planId);
    return withPlan(
      changed.copyWith(exercises: [...changed.exercises]..removeAt(index)),
    );
  }

  TrainingImportDraft _withPlans(List<ImportedPlan> plans) =>
      TrainingImportDraft(plans: plans, unassignedImages: unassignedImages);

  /// Neue eigene Übungen, Pläne und beendete Trainings. [known] sind die IDs
  /// der Übungen, die es schon gibt.
  TrainingImport build(IdFactory newId, {required Set<String> known}) {
    if (!canImport) throw StateError('Der Vorschlag hat offene Punkte.');
    final custom = <String, CatalogExercise>{
      for (final plan in plans)
        for (final item in plan.exercises)
          if (!known.contains(item.exercise!.id))
            item.exercise!.id: item.exercise!,
    };
    final built = [for (final plan in plans) plan._toPlan(newId)];
    return (
      customExercises: [...custom.values],
      plans: built,
      workouts: [
        for (final (index, plan) in plans.indexed)
          ?plan._toWorkout(built[index], newId),
      ],
    );
  }
}

bool _sameName(String a, String b) =>
    a.trim().toLowerCase() == b.trim().toLowerCase();
