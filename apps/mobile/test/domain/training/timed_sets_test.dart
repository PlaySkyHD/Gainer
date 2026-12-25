import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/training/exercise_catalog_model.dart';
import 'package:gainer_mobile/domain/models/training/previous_values.dart';
import 'package:gainer_mobile/domain/models/training/timed_sets.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/domain/models/training/workout_rules.dart';
import 'package:gainer_mobile/domain/models/training/workout_validation.dart';

LoggedSet _set({double? kg, int? reps, int? seconds, int? meters}) =>
    LoggedSet.withValues(
      setId: 's',
      values: (
        weightKg: kg,
        repetitions: reps,
        durationSeconds: seconds,
        distanceMeters: meters,
      ),
    );

Workout _workout(WorkoutBlock block) => Workout(
  workoutId: 'w',
  title: 'Rumpf',
  startedAtUtc: DateTime.utc(2026, 12, 1, 8),
  endedAtUtc: DateTime.utc(2026, 12, 1, 9),
  previousValueSource: PreviousValueSource.exercise,
  exercises: [block],
);

WorkoutBlock _plank(ExerciseKind kind, List<LoggedSet> sets) => WorkoutBlock(
  workoutExerciseId: 'b',
  sourceExerciseId: 'plank',
  exerciseNameSnapshot: 'Unterarmstütz',
  exerciseTypeSnapshot: kind,
  sets: sets,
);

void main() {
  group('Vollständigkeit je Übungstyp', () {
    final cases = <(String, ExerciseKind, LoggedSet, bool)>[
      ('Zeit mit Dauer', ExerciseKind.duration, _set(seconds: 1), true),
      ('Zeit nur mit Wdh.', ExerciseKind.duration, _set(reps: 60), false),
      ('Zeit nur mit Strecke', ExerciseKind.duration, _set(meters: 5), false),
      (
        'Zeit mit Gewicht ohne Gewicht',
        ExerciseKind.durationLoaded,
        _set(seconds: 45),
        true,
      ),
      ('nur Gewicht', ExerciseKind.durationLoaded, _set(kg: 10), false),
      ('Tragen über Meter', ExerciseKind.carry, _set(kg: 32, meters: 1), true),
      ('Tragen auf Zeit', ExerciseKind.carry, _set(kg: 32, seconds: 45), true),
      ('Tragen ohne Gewicht', ExerciseKind.carry, _set(meters: 40), false),
      ('Tragen nur mit Gewicht', ExerciseKind.carry, _set(kg: 32), false),
      (
        'Kraft mit Dauer',
        ExerciseKind.strength,
        _set(kg: 80, seconds: 9),
        false,
      ),
    ];
    for (final (name, kind, set, recorded) in cases) {
      test(name, () => expect(isSetRecorded(set, kind), recorded));
    }
  });

  test('beim Tausch bleibt nur, was der neue Übungstyp kennt', () {
    final full = _set(
      kg: 32,
      reps: 8,
      seconds: 45,
      meters: 40,
    ).copyWith(rir: () => 2);

    final repetitions = setForKind(full, ExerciseKind.strength);
    expect(repetitions.values, _set(kg: 32, reps: 8).values);
    expect(repetitions.rir, 2);
    final held = setForKind(full, ExerciseKind.durationLoaded);
    expect(held.values, _set(kg: 32, seconds: 45).values);
    // „Auf Zeit“ hat kein Gewichtsfeld: Ein Rest wäre unsichtbar.
    expect(
      setForKind(full, ExerciseKind.duration).values,
      _set(seconds: 45).values,
    );
    expect(held.rir, isNull);
    final carried = setForKind(full, ExerciseKind.carry);
    expect(carried.values, _set(kg: 32, seconds: 45, meters: 40).values);
    expect(carried.rir, isNull);
  });

  test('Vorwerte füllen Dauer und Strecke nur, wenn beide leer sind', () {
    final previous = _set(kg: 32, meters: 40);

    expect(withPreviousValues(_set(), previous).values, previous.values);
    expect(
      withPreviousValues(_set(seconds: 45), previous).values,
      _set(kg: 32, seconds: 45).values,
    );
    expect(
      withPreviousValues(_set(kg: 24, meters: 30), previous).values,
      _set(kg: 24, meters: 30).values,
    );
  });

  test('Texte je Typ, sichtbar und für VoiceOver', () {
    String? text(LoggedSet set, ExerciseKind kind, [WeightUnit? unit]) =>
        timedSetText(set, kind, unit ?? WeightUnit.kg);

    expect(text(_set(seconds: 59), ExerciseKind.duration), '59 s');
    expect(text(_set(seconds: 60), ExerciseKind.duration), '1:00 min');
    expect(text(_set(seconds: 605), ExerciseKind.duration), '10:05 min');
    expect(
      text(_set(kg: 10, seconds: 45), ExerciseKind.durationLoaded),
      '+10 kg · 45 s',
    );
    expect(text(_set(kg: 0, seconds: 45), ExerciseKind.durationLoaded), '45 s');
    expect(text(_set(kg: 32, meters: 40), ExerciseKind.carry), '32 kg · 40 m');
    expect(
      text(_set(kg: 32, meters: 40), ExerciseKind.carry, WeightUnit.lbs),
      '70,55 lbs · 40 m',
    );
    // Ein Gewicht oder eine Strecke, die der Typ nicht zeigt, steht nicht da.
    expect(
      text(_set(kg: 5, seconds: 45, meters: 9), ExerciseKind.duration),
      '45 s',
    );
    expect(text(_set(), ExerciseKind.carry), isNull);
    expect(
      spokenTimedSet(
        _set(kg: 32, seconds: 61, meters: 40),
        ExerciseKind.carry,
        WeightUnit.kg,
      ),
      '32 Kilogramm, 40 Meter, 1 Minute 1 Sekunde',
    );
    expect(spokenSetDuration(120), '2 Minuten');
  });

  test('Eingaben gelten als ganze Zahl von 1 bis zur Grenze', () {
    expect(parseWholeInput(' 45 ', maxSetDurationSeconds), 45);
    expect(parseWholeInput('', maxSetDurationSeconds), isNull);
    expect(parseWholeInput('7200', maxSetDurationSeconds), 7200);
    for (final input in ['0', '7201', '4,5', '-3', 'abc']) {
      expect(
        () => parseWholeInput(input, maxSetDurationSeconds),
        throwsFormatException,
        reason: input,
      );
    }
  });

  test('die Prüfung vor dem Senden kennt die Grenzen des Servers', () {
    Map<String, String> errors(LoggedSet set) {
      try {
        validateWorkout(_workout(_plank(ExerciseKind.carry, [set])));
        return const {};
      } on WorkoutValidationException catch (error) {
        return error.fields;
      }
    }

    expect(errors(_set(kg: 1, seconds: 7200, meters: 10000)), isEmpty);
    expect(errors(_set(seconds: 1, meters: 1)), isEmpty);
    expect(errors(_set(seconds: 0)).keys.single, endsWith('durationSeconds'));
    expect(errors(_set(seconds: 7201)), hasLength(1));
    expect(errors(_set(meters: 0)).keys.single, endsWith('distanceMeters'));
    expect(errors(_set(meters: 10001)), hasLength(1));
  });

  test('Wiederholen nimmt den heutigen Typ, das alte Training bleibt', () {
    final old = _workout(_plank(ExerciseKind.bodyweightOnly, [_set(reps: 60)]));
    var next = 0;
    Workout repeat(List<CatalogExercise> catalog) => workoutFromRepeat(
      old,
      catalog,
      () => 'id-${next++}',
      DateTime.utc(2026, 12, 20, 8),
      PreviousValueSource.exercise,
    );

    final repeated = repeat(const [
      CatalogExercise(
        id: 'plank',
        name: 'Unterarmstütz',
        exerciseType: ExerciseKind.duration,
        isBase: true,
      ),
    ]);
    expect(
      repeated.exercises.single.exerciseTypeSnapshot,
      ExerciseKind.duration,
    );
    expect(
      previousValuesFor(repeated, [
        old,
      ])[repeated.exercises.single.workoutExerciseId],
      [null],
    );
    expect(
      old.exercises.single.exerciseTypeSnapshot,
      ExerciseKind.bodyweightOnly,
    );
    // Ohne Katalogeintrag bleibt der Typ des alten Trainings.
    expect(
      repeat(const []).exercises.single.exerciseTypeSnapshot,
      ExerciseKind.bodyweightOnly,
    );
  });
}
