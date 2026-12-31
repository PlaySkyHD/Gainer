import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/exercise_catalog_model.dart';
import 'package:gainer_mobile/domain/models/training/training_import_draft.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';

CatalogExercise _exercise(
  String id,
  String name, {
  ExerciseKind kind = ExerciseKind.strength,
  bool isBase = true,
}) => CatalogExercise(id: id, name: name, exerciseType: kind, isBase: isBase);

final _bench = _exercise('bench', 'Bankdrücken');
final _row = _exercise('row', 'Rudern');

ImportedSet _set({
  double? kg,
  int? reps,
  int? seconds,
  SetType type = SetType.normal,
}) => ImportedSet.read(
  type: type,
  weight: kg,
  unit: WeightUnit.kg,
  repetitions: reps,
  durationSeconds: seconds,
);

ImportedPlan _plan(
  List<ImportedExercise> exercises, {
  int id = 0,
  String name = 'Push',
  bool dated = true,
}) => ImportedPlan(
  id: id,
  name: name,
  time: dated ? ImportedWorkoutTime(day: LocalDay(2026, 12, 21)) : null,
  exercises: exercises,
);

ImportedExercise _imported(
  CatalogExercise? exercise, {
  String name = 'Bench Press',
  String? catalogId,
  int? group,
  int? planned,
  List<ImportedSet> sets = const [],
}) => ImportedExercise(
  nameInImage: name,
  catalogId: catalogId,
  exercise: exercise,
  supersetGroup: group,
  plannedSets: planned,
  sets: sets,
);

TrainingImport _build(TrainingImportDraft draft, {Set<String>? known}) {
  var id = 0;
  return draft.build(() => 'new-${id++}', known: known ?? {'bench', 'row'});
}

void main() {
  final now = DateTime(2026, 12, 31, 18);

  test('225 lb werden 102,06 kg; 0 Wiederholungen gelten als leer', () {
    final set = ImportedSet.read(
      type: SetType.normal,
      weight: 225,
      unit: WeightUnit.lbs,
      repetitions: 0,
    );
    expect(set.values.weightKg, 102.06);
    expect(set.values.repetitions, isNull);
  });

  for (final kind in ExerciseKind.values) {
    test(
      '$kind: ein Gewicht ohne Einheit fehlt, bis eines eingetragen ist',
      () {
        final set = ImportedSet.read(
          type: SetType.normal,
          weight: 20,
          repetitions: 8,
          durationSeconds: 30,
        );
        expect(set.values.weightKg, isNull);
        expect(set.missing(kind), {if (kind.hasWeight) ImportedValue.weight});
        expect(set.isComplete(kind), !kind.hasWeight);

        final filled = set.withValues((
          weightKg: 0,
          repetitions: 8,
          durationSeconds: 30,
          distanceMeters: null,
        ));
        expect(filled.missing(kind), isEmpty);
        expect(filled.isComplete(kind), isTrue);
      },
    );
  }

  test('ohne Wiederholungen bei Satz 3: Training 2 Sätze, Plan 3', () {
    final item = _imported(
      _bench,
      sets: [_set(kg: 80, reps: 8), _set(kg: 80, reps: 8), _set(kg: 80)],
    );
    expect(item.missingValues, 1);
    expect(item.sets.last.missing(ExerciseKind.strength), {
      ImportedValue.repetitions,
    });

    final built = _build(
      TrainingImportDraft(
        plans: [
          _plan([item]),
        ],
      ),
    );
    expect(built.plans.single.entries.single.workingSets, 3);
    expect(built.workouts.single.exercises.single.sets, hasLength(2));
  });

  test('Satzzahl des Plans: gezeigt, sonst trainiert, sonst 3; Aufwärmsätze '
      'zählen getrennt', () {
    final sets = [
      _set(kg: 40, reps: 10, type: SetType.warmup),
      _set(kg: 80, reps: 8),
      _set(kg: 80, reps: 8, type: SetType.dropset),
    ];
    expect(_imported(_bench, planned: 5, sets: sets).workingSets, 5);
    expect(_imported(_bench, sets: sets).workingSets, 2);
    expect(_imported(_bench, sets: sets).warmupSets, 1);
    expect(_imported(_bench).workingSets, 3);
    expect(_imported(_bench, planned: 0).workingSets, 1);
    expect(
      _imported(
        _bench,
        planned: 50,
        sets: List.filled(30, _set(type: SetType.warmup)),
      ),
      isA<ImportedExercise>()
          .having((item) => item.warmupSets, 'Aufwärmsätze', 20)
          .having((item) => item.workingSets, 'Arbeitssätze', 30),
    );
  });

  test('Pflichtwerte und Umwandlung folgen der Übungsart', () {
    final all = _set(kg: 20, reps: 8, seconds: 45);
    LoggedSet logged(ExerciseKind kind) => all.toLoggedSet('id', kind);
    expect(logged(ExerciseKind.strength).durationSeconds, isNull);
    expect(logged(ExerciseKind.bodyweightOnly).weightKg, isNull);
    expect(logged(ExerciseKind.duration).repetitions, isNull);
    expect(logged(ExerciseKind.duration).weightKg, isNull);
    expect(logged(ExerciseKind.duration).durationSeconds, 45);

    final empty = _set();
    expect(empty.missing(ExerciseKind.strength), {
      ImportedValue.weight,
      ImportedValue.repetitions,
    });
    expect(empty.missing(ExerciseKind.bodyweightLoaded), {
      ImportedValue.repetitions,
    });
    expect(empty.missing(ExerciseKind.durationLoaded), {
      ImportedValue.duration,
    });
    expect(empty.missing(ExerciseKind.carry), {
      ImportedValue.weight,
      ImportedValue.duration,
    });
  });

  test('offene Punkte sperren und stehen in einem Satz', () {
    final set = [_set(kg: 80, reps: 8)];
    var draft = TrainingImportDraft(
      plans: [
        _plan([
          _imported(null, sets: set),
          _imported(_row, sets: set),
        ], dated: false),
        _plan([_imported(null, name: 'Dips')], id: 1, name: ' ', dated: false),
      ],
    );
    expect(draft.openPoints, '2 Übungen, 1 Datum, 1 Planname');
    expect(draft.canImport, isFalse);
    expect(() => _build(draft), throwsStateError);

    draft = draft
        .assign(0, 0, _bench)
        .withoutExercise(1, 0)
        .withPlan(draft.plan(0).copyWith(includesWorkout: false));
    // Der Plan ohne letzte Übung ist weg; withPlan setzte den alten Stand von
    // Plan 0 wieder ein, dessen Übung noch offen ist.
    expect(draft.plans.map((plan) => plan.id), [0]);
    expect(draft.openPoints, '1 Übung');
    draft = draft.assign(0, 0, _bench);
    expect(draft.canImport, isTrue);
    expect(_build(draft).workouts, isEmpty);
    expect(draft.withoutPlan(0).canImport, isFalse);
  });

  test('ohne vollständigen Satz braucht der Plan kein Datum und bekommt kein '
      'Training', () {
    final draft = TrainingImportDraft(
      plans: [
        _plan([
          _imported(_bench, sets: [_set(kg: 80)]),
        ], dated: false),
      ],
    );
    expect(draft.openPoints, isNull);
    expect(_build(draft).workouts, isEmpty);
    expect(_build(draft).plans, hasLength(1));
  });

  test('eine offene Übung mit Werten verlangt schon ein Datum', () {
    ImportedPlan plan(List<ImportedSet> sets) =>
        _plan([_imported(null, sets: sets)], dated: false);
    expect(plan([_set(seconds: 30)]).needsDate, isTrue);
    expect(plan([_set()]).needsDate, isFalse);
    expect(plan(const []).needsDate, isFalse);
  });

  group('resolve', () {
    test('nimmt den Katalog, sonst eine gleichnamige eigene Übung', () {
      final own = _exercise('own', 'Meine Presse', isBase: false);
      final draft = TrainingImportDraft(
        plans: [
          _plan([
            _imported(null, catalogId: 'bench'),
            _imported(null, name: ' meine PRESSE '),
            _imported(null, name: 'Rudern'),
            _imported(null, catalogId: 'unbekannt', name: 'Zercher'),
          ], name: ''),
        ],
      ).resolve([_bench, _row, own], now);
      final plan = draft.plans.single;
      expect(plan.name, 'Plan 1');
      expect(plan.exercises.map((item) => item.exercise?.id), [
        'bench',
        'own',
        // Gleichnamige Katalogübungen ordnet nur der Server zu.
        null,
        null,
      ]);
      expect(plan.exercises[0].differingName, 'Bench Press');
      expect(plan.exercises[1].differingName, isNull);
    });

    ImportedWorkoutTime? timeAt(LocalDay day, DateTime now) =>
        TrainingImportDraft(
          plans: [
            ImportedPlan(
              id: 0,
              name: 'A',
              time: ImportedWorkoutTime(day: day),
            ),
          ],
        ).resolve(const [], now).plans.single.time;

    test('schlägt 12:00 und 60 Minuten vor, heute vor dem Ende jetzt minus '
        'Dauer', () {
      final past = timeAt(LocalDay(2026, 12, 21), now)!;
      expect(past.startedAt, DateTime(2026, 12, 21, 12));
      expect(past.durationMinutes, 60);

      final today = timeAt(
        LocalDay(2026, 12, 31),
        DateTime(2026, 12, 31, 10, 30),
      )!;
      expect(today.startedAt, DateTime(2026, 12, 31, 9, 30));
      expect(today.isOver(DateTime(2026, 12, 31, 10, 30)), isTrue);
    });

    test('verwirft ein Datum, dessen Training nicht vorbei sein kann', () {
      expect(
        timeAt(LocalDay(2026, 12, 31), DateTime(2026, 12, 31, 0, 30)),
        isNull,
      );
      expect(timeAt(LocalDay(2027, 1, 1), now), isNull);
    });
  });

  test('gleiche offene Namen bekommen zusammen eine eigene Übung', () {
    final own = _exercise('own', 'Zercher', isBase: false);
    final draft = TrainingImportDraft(
      plans: [
        _plan([_imported(null, name: 'Zercher'), _imported(_bench)]),
        _plan([
          _imported(null, name: 'zercher '),
          _imported(null, name: 'Dips'),
        ], id: 1),
      ],
    ).assign(0, 0, own);
    expect(draft.openExercises, 1);

    final built = _build(draft.assign(1, 1, _row));
    expect(built.customExercises.map((exercise) => exercise.id), ['own']);
    // Eine schon zugeordnete Übung ändert nur die eigene Zeile.
    final changed = draft.assign(0, 0, _bench);
    expect(changed.plan(1).exercises.first.exercise!.id, 'own');
  });

  test('Supersätze: nur Nachbarn, im Plan und im Training mit eigener ID', () {
    final sets = [_set(kg: 80, reps: 8)];
    final plan = _plan([
      _imported(_bench, group: 1, sets: sets),
      _imported(_row, group: 1, sets: sets),
      _imported(_bench, group: 2, sets: sets),
      _imported(_row, sets: sets),
      _imported(_bench, group: 2, sets: sets),
    ]);
    expect(
      [for (var i = 0; i < 5; i++) plan.supersetLetter(i)],
      ['A', 'B', null, null, null],
    );
    final built = _build(TrainingImportDraft(plans: [plan]));
    final ids = built.plans.single.entries.map((e) => e.supersetId).toList();
    expect(ids.first, isNotNull);
    expect(ids[1], ids.first);
    expect(ids.skip(2), everyElement(isNull));
    final blocks = built.workouts.single.exercises;
    expect(blocks[1].supersetId, blocks[0].supersetId);
    expect(blocks[0].supersetId, isNot(ids.first));
  });

  test('das Training trägt Titel, Plan, Ende und keine Satzzeiten', () {
    final built = _build(
      TrainingImportDraft(
        plans: [
          _plan([
            _imported(
              _bench,
              sets: [
                _set(kg: 40, reps: 10, type: SetType.warmup),
                _set(kg: 80, reps: 8),
              ],
            ),
          ], name: ' Push '),
        ],
      ),
    );
    final workout = built.workouts.single;
    expect(workout.title, 'Push');
    expect(workout.sourcePlanId, built.plans.single.planId);
    expect(workout.startedAtUtc, DateTime(2026, 12, 21, 12).toUtc());
    expect(workout.endedAtUtc, DateTime(2026, 12, 21, 13).toUtc());
    final sets = workout.exercises.single.sets;
    expect(sets.map((set) => set.setType), [SetType.warmup, SetType.normal]);
    expect(sets.map((set) => set.completedAtUtc), everyElement(isNull));
    expect(built.customExercises, isEmpty);
  });
}
