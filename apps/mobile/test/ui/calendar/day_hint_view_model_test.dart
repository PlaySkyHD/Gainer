import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/insights/day_hint_source.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';
import 'package:gainer_mobile/domain/models/health/daily_recovery.dart';
import 'package:gainer_mobile/domain/models/training/day_hint.dart';
import 'package:gainer_mobile/domain/models/training/exercise_catalog_model.dart';
import 'package:gainer_mobile/domain/models/training/training_plan_model.dart';
import 'package:gainer_mobile/domain/models/training/training_schedule.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/features/calendar/day_hint_view_model.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';

import '../training/training_test_support.dart';

final _today = LocalDay(2026, 10, 22);

/// Quelle im Speicher mit Kreuzheben, dessen Wiederholungen zweimal fallen.
class _FakeSource implements DayHintSource {
  List<Workout> workouts = [_deadlift(9, 10), _deadlift(6, 8), _deadlift(3, 6)];
  List<DailyCheckIn> checkIns = const [];
  LocalDay? dismissed;
  bool failInputs = false;
  bool failSave = false;

  List<DailyRecoveryDay> recoveryDays = const [];

  /// Hält [readInputs] an, bis er fertig ist.
  Completer<void>? gate;

  @override
  Future<DayHintInputs> readInputs() async {
    final snapshot = [...workouts];
    await gate?.future;
    if (failInputs) throw StateError('nicht lesbar');
    return (
      workouts: snapshot,
      checkIns: checkIns,
      catalog: const <CatalogExercise>[],
      bodyGoals: const <BodyGoal>[],
      recoveryDays: recoveryDays,
      suggestionsEnabled: true,
    );
  }

  @override
  Future<LocalDay?> readDismissedDay() async => dismissed;

  @override
  Future<void> saveDismissedDay(LocalDay day) async {
    if (failSave) throw StateError('voll');
    dismissed = day;
  }
}

Workout _deadlift(int daysAgo, int repetitions) {
  final day = _today.addDays(-daysAgo);
  final start = DateTime.utc(day.year, day.month, day.day, 10);
  return Workout(
    workoutId: 'w$daysAgo',
    title: 'Pull',
    startedAtUtc: start,
    endedAtUtc: start.add(const Duration(hours: 1)),
    previousValueSource: PreviousValueSource.exercise,
    exercises: [
      WorkoutBlock(
        workoutExerciseId: 'b$daysAgo',
        sourceExerciseId: 'dl',
        exerciseNameSnapshot: 'Kreuzheben',
        exerciseTypeSnapshot: ExerciseKind.strength,
        sets: [
          for (var i = 0; i < 3; i++)
            LoggedSet(
              setId: 's$daysAgo-$i',
              weightKg: 100,
              repetitions: repetitions,
            ),
        ],
      ),
    ],
  );
}

/// Täglich „Pull“ mit Kreuzheben, seit dem [from]. Tag; ohne Angabe ab
/// [today], also ohne verpasstes Training.
TrainingScheduleProjection _projection({
  LocalDay? today,
  LocalDay? from,
  RepetitionRange? target,
}) {
  final day = today ?? _today;
  return TrainingScheduleProjection(
    schedule: TrainingSchedule(
      scheduleId: 's',
      mode: TrainingScheduleMode.cycle,
      anchorDate: from ?? day,
      validFrom: from ?? day,
      slots: const [TrainingScheduleSlot(planId: 'p')],
    ),
    plans: [
      TrainingPlanModel(
        planId: 'p',
        name: 'Pull',
        previousValueSource: PreviousValueSource.exercise,
        entries: [
          PlanEntry(entryId: 'e', exerciseId: 'dl', repetitionTarget: target),
        ],
      ),
    ],
    workouts: const [],
    today: day,
  );
}

final _shortNight = DailyCheckIn(
  localDate: _today.toIso(),
  weightKg: 80,
  caloriesKcal: null,
  proteinGrams: null,
  carbohydrateGrams: null,
  fatGrams: null,
  steps: null,
  sleepMinutes: 300,
  createdAtUtc: '2026-10-22T06:00:00Z',
  updatedAtUtc: '2026-10-22T06:00:00Z',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TrainingHarness harness;
  late ActiveWorkoutController active;
  late _FakeSource source;
  late LocalDay today;

  setUp(() async {
    harness = await TrainingHarness.create(now: DateTime.utc(2026, 10, 22, 10));
    active = ActiveWorkoutController(harness.repository);
    source = _FakeSource();
    today = _today;
  });

  tearDown(() async {
    active.dispose();
    await harness.dispose();
  });

  DayHintViewModel create([DayHintSource? other]) {
    final model = DayHintViewModel(
      source: other ?? source,
      activeWorkout: active,
      today: () => today,
    );
    addTearDown(model.dispose);
    return model;
  }

  test('erst nach dem Laden gibt es einen Hinweis', () async {
    final model = create();
    expect(model.hintFor(_projection()), isNull);

    await model.load();

    expect(model.hintFor(_projection()), isA<DeloadHint>());
  });

  test('gleiche Eingaben rechnen nicht neu, geänderte schon', () async {
    final model = create();
    await model.load();
    final first = model.hintFor(_projection())! as DeloadHint;

    source.workouts = [_deadlift(9, 10), _deadlift(6, 8), _deadlift(3, 6)];
    await model.load();
    final again = model.hintFor(_projection())! as DeloadHint;
    expect(again.exercise, same(first.exercise));

    source.workouts = [_deadlift(9, 8), _deadlift(6, 8), _deadlift(3, 9)];
    await model.load();
    expect(model.hintFor(_projection()), isNull);
  });

  test('neue Erholungswerte rechnen neu', () async {
    final model = create();
    await model.load();
    final first = model.hintFor(_projection())! as DeloadHint;

    source.recoveryDays = [
      DailyRecoveryDay(localDate: _today.toIso(), sleepMinutes: 455),
    ];
    await model.load();
    final again = model.hintFor(_projection())! as DeloadHint;
    expect(again.exercise, isNot(same(first.exercise)));
  });

  test('Lesefehler: nur das verpasste Training bleibt möglich', () async {
    source.failInputs = true;
    final model = create();
    await model.load();

    expect(model.hintFor(_projection()), isNull);
    expect(
      model.hintFor(_projection(from: _today.addDays(-1))),
      isA<MissedTrainingHint>(),
    );
  });

  group('ausblenden', () {
    test('gilt für alle Ränge bis zum nächsten Tag', () async {
      final model = create();
      await model.load();
      await model.dismiss(_today);

      expect(model.hintFor(_projection(from: _today.addDays(-1))), isNull);

      today = _today.addDays(1);
      // Der Kalender zählt schon den neuen Tag, die Analyse noch nicht.
      expect(model.hintFor(_projection(today: today)), isNull);
      await model.load();
      expect(model.hintFor(_projection(today: today)), isA<DeloadHint>());
    });

    test('schlägt das Speichern fehl, bis zum Neustart', () async {
      source.failSave = true;
      final model = create();
      await model.load();
      await model.dismiss(_today);
      await model.load();
      expect(model.hintFor(_projection()), isNull);

      final restarted = create();
      await restarted.load();
      expect(restarted.hintFor(_projection()), isNotNull);
    });

    test('übersteht einen Neustart, nur im eigenen Konto', () async {
      final other = await TrainingHarness.create();
      addTearDown(other.dispose);
      await LocalDayHintSource(training: harness.repository)
          .saveDismissedDay(_today);

      expect(
        await LocalDayHintSource(training: harness.repository)
            .readDismissedDay(),
        _today,
      );
      expect(
        await LocalDayHintSource(training: other.repository).readDismissedDay(),
        isNull,
      );
      // Nichts davon wartet auf den Sync.
      expect(await harness.store.readOutbox(), isEmpty);
    });
  });

  test('Training: kein Hinweis, danach erst mit dem neuen Stand', () async {
    final model = create();
    await model.load();
    final workout = await harness.repository.startEmpty();

    // Ein Ladevorgang von vor dem Start darf den alten Stand nicht
    // zurückbringen.
    source.gate = Completer<void>();
    final early = model.load();
    await active.load();
    expect(model.hintFor(_projection()), isNull);
    source.gate!.complete();
    await early;
    expect(model.hintFor(_projection()), isNull);

    source.gate = Completer<void>();
    harness.now = harness.now.add(const Duration(hours: 1));
    final finished = await harness.repository.finishWorkout(workout.workoutId);
    source.workouts = [...source.workouts, finished];
    await active.load();
    // Die Projektion des Kalenders kennt das beendete Training noch nicht.
    expect(model.hintFor(_projection()), isNull);
    source.gate!.complete();
    await pumpEventQueue();
    expect(model.hintFor(_projection()), isNull);
  });

  test('rechnet mit dem Ziel des heute offenen Plans und bei geändertem Ziel '
      'neu (#1349)', () async {
    source
      ..workouts = [_deadlift(9, 6), _deadlift(6, 7), _deadlift(3, 8)]
      ..checkIns = [_shortNight];
    final model = create();
    await model.load();

    // 8 Wdh.: im Bereich 6–12 nur steigern, die kurze Nacht bremst nichts.
    expect(model.hintFor(_projection()), isNull);
    expect(
      model.hintFor(_projection(target: (low: 6, high: 8))),
      isA<ShortNightHint>(),
    );
    expect(model.hintFor(_projection(target: (low: 8, high: 10))), isNull);
  });
}
