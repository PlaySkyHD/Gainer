import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/native/watch_set_values.dart';
import 'package:gainer_mobile/data/services/platform/watch_platform.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';

Workout _workout(String id, List<LoggedSet> sets) => Workout(
  workoutId: id,
  title: 'Push',
  startedAtUtc: DateTime.utc(2026, 12, 10, 9),
  previousValueSource: PreviousValueSource.exercise,
  exercises: [_block(ExerciseKind.strength, sets)],
);

WorkoutBlock _block(ExerciseKind kind, List<LoggedSet> sets) => WorkoutBlock(
  workoutExerciseId: 'b1',
  sourceExerciseId: 'source',
  exerciseNameSnapshot: 'Bankdrücken',
  exerciseTypeSnapshot: kind,
  sets: sets,
);

SetValues _values({
  double? weightKg,
  int? repetitions,
  int? durationSeconds,
  int? distanceMeters,
}) => (
  weightKg: weightKg,
  repetitions: repetitions,
  durationSeconds: durationSeconds,
  distanceMeters: distanceMeters,
);

void main() {
  group('Änderungszeiten am iPhone', () {
    var now = DateTime.utc(2026, 12, 10, 9);
    late WatchSetChangeTracker tracker;

    setUp(() {
      now = DateTime.utc(2026, 12, 10, 9);
      tracker = WatchSetChangeTracker(() => now);
    });

    test('der erste Blick auf ein Training merkt keine Zeit', () {
      tracker.observe(
        _workout('w1', const [
          LoggedSet(setId: 's1', weightKg: 80, repetitions: 8),
        ]),
      );
      expect(tracker.changedAt('s1'), isNull);
    });

    test('Änderungen und neue Sätze mit Werten bekommen die aktuelle Zeit', () {
      tracker.observe(
        _workout('w1', const [LoggedSet(setId: 's1', weightKg: 80)]),
      );
      now = now.add(const Duration(seconds: 30));
      tracker.observe(
        _workout('w1', const [
          LoggedSet(setId: 's1', weightKg: 80, repetitions: 8),
          LoggedSet(setId: 's2'),
          LoggedSet(setId: 's3', weightKg: 80, repetitions: 8),
        ]),
      );
      expect(tracker.changedAt('s1'), now);
      expect(tracker.changedAt('s2'), isNull);
      expect(tracker.changedAt('s3'), now);

      // RIR, Notiz und Satztyp sind keine Werte-Änderung.
      final stamped = now;
      now = now.add(const Duration(seconds: 30));
      tracker.observe(
        _workout('w1', const [
          LoggedSet(setId: 's1', weightKg: 80, repetitions: 8, rir: 2),
          LoggedSet(setId: 's2', notes: 'eng'),
        ]),
      );
      expect(tracker.changedAt('s1'), stamped);
      expect(tracker.changedAt('s2'), isNull);
      // Ein entfernter Satz verliert seine Zeit.
      expect(tracker.changedAt('s3'), isNull);
    });

    test('ein anderes Training beginnt ohne Zeiten', () {
      tracker.observe(_workout('w1', const [LoggedSet(setId: 's1')]));
      tracker.observe(
        _workout('w1', const [LoggedSet(setId: 's1', repetitions: 8)]),
      );
      expect(tracker.changedAt('s1'), now);
      tracker.observe(
        _workout('w2', const [LoggedSet(setId: 's1', repetitions: 9)]),
      );
      expect(tracker.changedAt('s1'), isNull);
    });
  });

  test('Letzte Änderung gilt, gleiche Zeit gilt für das iPhone', () {
    final t = DateTime.utc(2026, 12, 10, 9);
    final later = t.add(const Duration(seconds: 1));
    expect(watchValuesWin(), isTrue);
    expect(watchValuesWin(changedAt: t), isFalse);
    expect(watchValuesWin(editedAt: t), isTrue);
    expect(watchValuesWin(editedAt: later, changedAt: t), isTrue);
    expect(watchValuesWin(editedAt: t, changedAt: t), isFalse);
    expect(watchValuesWin(editedAt: t, changedAt: later), isFalse);
  });

  test('Werte der Uhr gelten nur in den Grenzen einer Eingabe am iPhone', () {
    expect(
      validWatchValues(const WatchSetValues(weightKg: 0, repetitions: 1)),
      _values(weightKg: 0, repetitions: 1),
    );
    expect(
      validWatchValues(
        const WatchSetValues(
          weightKg: maxWeightKg,
          repetitions: maxRepetitions,
        ),
      ),
      _values(weightKg: maxWeightKg, repetitions: maxRepetitions),
    );
    expect(
      validWatchValues(const WatchSetValues(repetitions: 8)),
      _values(repetitions: 8),
    );
    expect(
      validWatchValues(
        const WatchSetValues(
          weightKg: 32,
          durationSeconds: maxSetDurationSeconds,
        ),
      ),
      _values(weightKg: 32, durationSeconds: maxSetDurationSeconds),
    );
    expect(
      validWatchValues(
        const WatchSetValues(distanceMeters: maxSetDistanceMeters),
      ),
      _values(distanceMeters: maxSetDistanceMeters),
    );
    for (final values in [
      const WatchSetValues(weightKg: 80),
      const WatchSetValues(weightKg: 80, repetitions: 0),
      const WatchSetValues(durationSeconds: 0),
      const WatchSetValues(durationSeconds: maxSetDurationSeconds + 1),
      const WatchSetValues(weightKg: 32, distanceMeters: 0),
      const WatchSetValues(distanceMeters: maxSetDistanceMeters + 1),
      const WatchSetValues(weightKg: 80, repetitions: 10001),
      const WatchSetValues(weightKg: -0.5, repetitions: 8),
      const WatchSetValues(weightKg: 10000.5, repetitions: 8),
      const WatchSetValues(weightKg: double.nan, repetitions: 8),
      const WatchSetValues(weightKg: double.infinity, repetitions: 8),
    ]) {
      expect(validWatchValues(values), isNull);
    }
  });

  group('Startwerte der Uhr', () {
    WatchSetInput input(
      ExerciseKind kind,
      List<LoggedSet> sets, {
      LoggedSet? previous,
      WeightUnit unit = WeightUnit.kg,
    }) => watchSetInput(
      block: _block(kind, sets),
      index: sets.length - 1,
      previous: previous,
      unit: unit,
      changedAt: null,
    );

    test('Wert am iPhone vor Vorwert vor letztem erfassten Satz', () {
      const previous = LoggedSet(setId: 'old', weightKg: 75, repetitions: 10);
      final typed = input(ExerciseKind.strength, const [
        LoggedSet(setId: 's1', weightKg: 60, repetitions: 8),
        LoggedSet(setId: 's2', repetitions: 6),
      ], previous: previous);
      expect((typed.weightKg, typed.repetitions), (75, 6));
      expect(typed.previousText, '75 × 10');

      final earlier = input(ExerciseKind.strength, const [
        LoggedSet(setId: 's1', weightKg: 60, repetitions: 8),
        LoggedSet(setId: 's2'),
      ]);
      expect((earlier.weightKg, earlier.repetitions), (60, 8));
      expect(earlier.previousText, isNull);
    });

    test('Dauer und Strecke kommen gemeinsam aus einer Quelle', () {
      final walk = LoggedSet.withValues(
        setId: 'old',
        values: _values(weightKg: 32, distanceMeters: 40),
      );
      final carry = input(ExerciseKind.carry, const [
        LoggedSet(setId: 's1'),
      ], previous: walk);
      expect(carry.weightKg, 32);
      expect(carry.repetitions, isNull);
      expect(carry.measured, (durationSeconds: null, distanceMeters: 40));
      expect(carry.previousText, '32 kg · 40 m');

      // Mit Strecke und Dauer vom letzten Mal steht auf der Uhr nur die Strecke.
      final both = LoggedSet.withValues(
        setId: 'old',
        values: _values(weightKg: 32, distanceMeters: 40, durationSeconds: 35),
      );
      expect(
        input(ExerciseKind.carry, const [
          LoggedSet(setId: 's1'),
        ], previous: both).previousText,
        '32 kg · 40 m',
      );
      expect(watchPrevious(both, ExerciseKind.carry).durationSeconds, isNull);
      expect(watchPrevious(both, ExerciseKind.duration), same(both));

      // Am iPhone steht schon eine Zeit: Die Uhr zeigt nicht zusätzlich Meter.
      final typed = input(ExerciseKind.carry, [
        LoggedSet.withValues(setId: 's1', values: _values(durationSeconds: 45)),
      ], previous: walk);
      expect(typed.measured, (durationSeconds: 45, distanceMeters: null));

      final hold = input(
        ExerciseKind.duration,
        const [LoggedSet(setId: 's1')],
        previous: LoggedSet.withValues(
          setId: 'old',
          values: _values(durationSeconds: 60),
        ),
      );
      expect(hold.weightKg, isNull);
      expect(hold.measured.durationSeconds, 60);
      expect(hold.previousText, '1:00 min');
    });

    test('Aufwärmsätze und nicht erfasste Sätze belegen nichts vor', () {
      final warmup = input(ExerciseKind.strength, const [
        LoggedSet(
          setId: 'w1',
          setType: SetType.warmup,
          weightKg: 40,
          repetitions: 10,
        ),
        LoggedSet(setId: 's1', repetitions: 5),
        LoggedSet(setId: 's2'),
      ]);
      expect((warmup.weightKg, warmup.repetitions), (null, null));
    });

    test('ohne Gewicht kein Startgewicht, Einheit für „zuletzt …“', () {
      final bodyweight = input(
        ExerciseKind.bodyweightOnly,
        const [LoggedSet(setId: 's1', weightKg: 10)],
        previous: const LoggedSet(setId: 'old', weightKg: 10, repetitions: 12),
      );
      expect(bodyweight.weightKg, isNull);
      expect(bodyweight.repetitions, 12);
      expect(bodyweight.previousText, '12 Wdh.');

      final pounds = input(
        ExerciseKind.assisted,
        const [LoggedSet(setId: 's1')],
        previous: const LoggedSet(setId: 'old', weightKg: 20, repetitions: 8),
        unit: WeightUnit.lbs,
      );
      expect(pounds.exerciseKind, ExerciseKind.assisted);
      expect(pounds.weightUnit, WeightUnit.lbs);
      expect(pounds.previousText, '44,09 × 8');
    });
  });
}
