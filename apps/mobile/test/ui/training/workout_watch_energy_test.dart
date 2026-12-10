import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/cardio/cardio_preferences.dart';
import 'package:gainer_mobile/data/repositories/training/training_log_repository.dart';
import 'package:gainer_mobile/data/repositories/training/workout_heart_rate_drafts.dart';
import 'package:gainer_mobile/data/repositories/training/workout_watch_metrics_drafts.dart';
import 'package:gainer_mobile/domain/models/training/unit_energy.dart';
import 'package:gainer_mobile/domain/models/training/watch_metrics.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/workout_heart_rate_recorder.dart';
import 'package:gainer_mobile/ui/features/training/workout_view_model.dart';
import 'package:gainer_mobile/ui/features/training/workout_watch_energy_recorder.dart';

import '../cardio/cardio_test_support.dart';
import 'training_test_support.dart';

/// Energie der Apple Watch im Krafttraining (#831).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final start = DateTime.utc(2026, 12, 10, 17);
  DateTime at(int seconds) => start.add(Duration(seconds: seconds));

  late TrainingHarness harness;
  late FakeHeartRate platform;
  late WorkoutWatchMetricsDrafts drafts;
  late Workout workout;
  final recorders = <WorkoutWatchEnergyRecorder>[];

  setUp(() async {
    harness = await TrainingHarness.create(
      now: start,
      energyPeople: FixedEnergyPeople.man(),
    );
    platform = FakeHeartRate()..sensorId = 'apple-watch';
    drafts = WorkoutWatchMetricsDrafts(harness.store);
    workout = await harness.seedWorkout(title: 'Push', start: start);
  });

  tearDown(() async {
    for (final recorder in recorders) {
      await recorder.close();
    }
    recorders.clear();
    await harness.database.close();
  });

  WorkoutWatchEnergyRecorder recorderFor(Workout workout) {
    final recorder = WorkoutWatchEnergyRecorder(
      workout: workout,
      platform: platform,
      drafts: drafts,
      autoPoll: false,
      clock: () => harness.now,
    );
    recorders.add(recorder);
    return recorder;
  }

  /// Stand der Uhr nach [seconds]; die Zeit des iPhones folgt ihm.
  void watchReports(int seconds, double kcal, {String? sessionId}) {
    harness.now = at(seconds);
    platform.watchMetrics = WatchMetricsReading(
      sessionId: sessionId ?? workout.workoutId,
      atUtc: at(seconds),
      activeEnergyKcal: kcal,
    );
  }

  group('WorkoutWatchEnergyRecorder', () {
    test('zählt die Stände der Uhr und rundet beim Beenden', () async {
      final recorder = recorderFor(workout);
      await recorder.load();
      expect(recorder.energyKcal.value, isNull);

      watchReports(600, 80);
      await recorder.poll();
      expect(recorder.energyKcal.value, 80);

      watchReports(3480, 239.6);
      expect(await recorder.energyForFinish(), 240);
      expect(recorder.energyKcal.value, 239.6);
    });

    test('Stände einer anderen Einheit zählen nicht', () async {
      final recorder = recorderFor(workout);
      await recorder.load();

      watchReports(600, 80, sessionId: 'cardio-1');

      expect(await recorder.energyForFinish(), isNull);
      expect(recorder.energyKcal.value, isNull);
    });

    test('nach einem App-Neustart zählt der Zwischenstand weiter', () async {
      final first = recorderFor(workout);
      await first.load();
      watchReports(600, 120);
      await first.poll();
      // Abmelden oder Hintergrund sichert den Stand.
      await first.close();

      final restarted = recorderFor(workout);
      await restarted.load();
      expect(restarted.energyKcal.value, 120);
      watchReports(700, 140);

      expect(await restarted.energyForFinish(), 140);
    });

    test('Ende verwirft den Zwischenstand', () async {
      final recorder = recorderFor(workout);
      await recorder.load();
      watchReports(600, 120);
      await recorder.poll();
      await recorder.close();
      expect(await drafts.read(), isNotNull);

      final next = recorderFor(workout);
      await next.load();
      await next.end();

      expect(await drafts.read(), isNull);
    });

    test('ein Zwischenstand eines anderen Trainings wird verworfen', () async {
      await drafts.write((
        workoutId: 'other',
        metrics: WatchMetrics.start(at(-600), energyKcal: 50),
        keepEnergy: false,
      ));
      final recorder = recorderFor(workout);
      await recorder.load();

      expect(await drafts.read(), isNull);
      expect(recorder.energyKcal.value, isNull);
    });

    test('ein fortgesetztes Training zählt ab seiner Uhrenergie', () async {
      harness.now = at(3600);
      await harness.repository.finishWorkout(
        workout.workoutId,
        watchEnergyKcal: 200,
      );
      final resumed = await harness.repository.resumeWorkout(workout.workoutId);
      final recorder = recorderFor(resumed);
      await recorder.load();
      watchReports(4800, 40);

      final kcal = await recorder.energyForFinish();
      final finished = await harness.repository.finishWorkout(
        workout.workoutId,
        watchEnergyKcal: kcal,
      );

      expect(finished.energy.energyKcal, 240);
      expect(finished.energy.method, UnitEnergyMethod.watch);
    });

    /// Beendet das Training mit 200 kcal der Uhr; das iPhone hält danach den
    /// letzten Stand der Uhr von kurz vor dem Ende und meldet ihn weiter.
    /// Fortgesetzt wird es in derselben App-Sitzung.
    Future<WorkoutWatchEnergyRecorder> resumeAfterWatchReading() async {
      watchReports(3590, 200);
      harness.now = at(3600);
      await harness.repository.finishWorkout(
        workout.workoutId,
        watchEnergyKcal: 200,
      );
      harness.now = at(4000);
      final resumed = await harness.repository.resumeWorkout(workout.workoutId);
      final recorder = recorderFor(resumed);
      await recorder.load();
      return recorder;
    }

    test(
      'ein fortgesetztes Training zählt den letzten Stand vor dem Ende nicht '
      'erneut',
      () async {
        final recorder = await resumeAfterWatchReading();
        expect(recorder.energyKcal.value, 200);
        expect(await recorder.energyForFinish(), 200);
        // Der Ausgangsstand ist sofort gesichert, nicht erst nach 15 s.
        expect((await drafts.read())?.metrics.lastEnergySum, 200);

        // Die Uhr beginnt nach dem Fortsetzen eine neue Sitzung ab 0.
        watchReports(4800, 40);

        expect(await recorder.energyForFinish(), 240);
      },
    );

    test('ein fortgesetztes Training zählt nur den Zuwachs, wenn die Uhr ihre '
        'Sitzung weiterführt', () async {
      final recorder = await resumeAfterWatchReading();

      // Die Uhr hat das Ende nicht erfahren und summiert weiter.
      watchReports(4800, 240);

      expect(await recorder.energyForFinish(), 240);
      expect(recorder.energyKcal.value, 240);
    });

    test('fehlt der gesicherte Beginn, zählt ein fortgesetztes Training ab '
        'seiner Uhrenergie weiter', () async {
      harness.now = at(3600);
      await harness.repository.finishWorkout(
        workout.workoutId,
        watchEnergyKcal: 200,
      );
      harness.now = at(4000);
      final resumed = await harness.repository.resumeWorkout(workout.workoutId);
      await drafts.clear();
      final recorder = recorderFor(resumed);
      await recorder.load();

      // Erster Stand einer neuen Uhrsitzung nach dem Fortsetzen.
      watchReports(4100, 30);

      expect(await recorder.energyForFinish(), 230);
    });

    test('ein abgelehntes Fortsetzen lässt den Zwischenstand des aktiven '
        'Trainings stehen', () async {
      harness.now = at(3600);
      await harness.repository.finishWorkout(
        workout.workoutId,
        watchEnergyKcal: 200,
      );
      final other = await harness.seedWorkout(title: 'Pull', start: at(4000));
      final otherDraft = (
        workoutId: other.workoutId,
        metrics: WatchMetrics.start(at(4000), energyKcal: 30),
        keepEnergy: false,
      );
      await drafts.write(otherDraft);

      await expectLater(
        harness.repository.resumeWorkout(workout.workoutId),
        throwsA(isA<ActiveWorkoutExistsException>()),
      );

      final stored = await drafts.read();
      expect(stored?.workoutId, other.workoutId);
      expect(stored?.metrics.energyKcal, 30);
    });

    test('nach einem App-Neustart zählt ein fortgesetztes Training den ersten '
        'Stand der neuen Uhrsitzung ganz', () async {
      harness.now = at(3600);
      await harness.repository.finishWorkout(
        workout.workoutId,
        watchEnergyKcal: 200,
      );
      harness.now = at(4000);
      final resumed = await harness.repository.resumeWorkout(workout.workoutId);
      await recorderFor(resumed).load();

      // iOS beendet die App im Hintergrund, bevor ein Stand ankommt; die Uhr
      // misst in ihrer neuen Sitzung weiter.
      platform.watchMetrics = WatchMetricsReading(
        sessionId: workout.workoutId,
        atUtc: at(4100),
        activeEnergyKcal: 30,
      );
      harness.now = at(4500);
      final restarted = recorderFor(resumed);
      await restarted.load();
      expect(restarted.energyKcal.value, 230);

      watchReports(4800, 50);
      expect(await restarted.energyForFinish(), 250);
    });

    test('ein fortgesetztes Training mit eingetragener Energie zeigt nur den '
        'Zuwachs der Uhr', () async {
      watchReports(3590, 200);
      harness.now = at(3600);
      final finished = await harness.repository.finishWorkout(
        workout.workoutId,
        watchEnergyKcal: 200,
      );
      await harness.repository.saveWorkout(
        finished.copyWith(
          energy: const UnitEnergyValue(
            energyKcal: 300,
            method: UnitEnergyMethod.manual,
          ),
        ),
      );
      harness.now = at(4000);
      final resumed = await harness.repository.resumeWorkout(workout.workoutId);
      final recorder = recorderFor(resumed);
      await recorder.load();
      expect(recorder.energyKcal.value, isNull);

      watchReports(4800, 240);
      await recorder.poll();
      expect(recorder.energyKcal.value, 40);

      final saved = await harness.repository.finishWorkout(
        workout.workoutId,
        watchEnergyKcal: await recorder.energyForFinish(),
      );
      expect(saved.energy.energyKcal, 300);
      expect(saved.energy.method, UnitEnergyMethod.manual);
    });
  });

  group('finishWorkout', () {
    test('übernimmt die Uhrenergie als „watch“ ohne Algorithmus', () async {
      harness.now = at(58 * 60);

      final finished = await harness.repository.finishWorkout(
        workout.workoutId,
        watchEnergyKcal: 240,
      );

      expect(
        finished.energy,
        const UnitEnergyValue(energyKcal: 240, method: UnitEnergyMethod.watch),
      );
    });

    test('eine eingegebene Energie bleibt', () async {
      await harness.repository.saveWorkout(
        workout.copyWith(
          energy: const UnitEnergyValue(
            energyKcal: 300,
            method: UnitEnergyMethod.manual,
          ),
        ),
      );
      harness.now = at(58 * 60);

      final finished = await harness.repository.finishWorkout(
        workout.workoutId,
        watchEnergyKcal: 240,
      );

      expect(finished.energy.energyKcal, 300);
      expect(finished.energy.method, UnitEnergyMethod.manual);
    });

    test('ohne Uhr schätzt es wie bisher mit MET', () async {
      harness.now = at(58 * 60);

      final finished = await harness.repository.finishWorkout(
        workout.workoutId,
      );

      expect(finished.energy.method, UnitEnergyMethod.met);
    });

    test(
      'ein fortgesetztes Training mit Schätzung behält sie, auch wenn die Uhr '
      'danach Energie liefert',
      () async {
        harness.now = at(58 * 60);
        final estimated = await harness.repository.finishWorkout(
          workout.workoutId,
        );
        expect(estimated.energy.method, UnitEnergyMethod.met);
        harness.now = at(60 * 60);
        final resumed = await harness.repository.resumeWorkout(
          workout.workoutId,
        );
        final recorder = recorderFor(resumed);
        await recorder.load();

        // Die Uhr misst nur den zweiten Abschnitt.
        watchReports(63 * 60, 40);
        await recorder.poll();
        expect(recorder.energyKcal.value, 40);
        expect((await drafts.read())?.keepEnergy, isTrue);

        final finished = await harness.repository.finishWorkout(
          workout.workoutId,
          watchEnergyKcal: await recorder.energyForFinish(),
        );

        // Die Schätzung gilt neu gerechnet für die ganze Dauer.
        expect(finished.energy.method, UnitEnergyMethod.met);
        expect(
          finished.energy.energyKcal,
          greaterThan(estimated.energy.energyKcal!),
        );
      },
    );

    test(
      'ein fortgesetztes Training ohne Energie übernimmt die Uhrenergie',
      () async {
        // Ohne Körperwerte gibt es keine Schätzung.
        final plain = await TrainingHarness.create(now: start);
        addTearDown(plain.database.close);
        final seeded = await plain.seedWorkout(title: 'Pull', start: start);
        plain.now = at(58 * 60);
        final ended = await plain.repository.finishWorkout(seeded.workoutId);
        expect(ended.energy.energyKcal, isNull);
        plain.now = at(60 * 60);
        final resumed = await plain.repository.resumeWorkout(seeded.workoutId);
        final recorder = WorkoutWatchEnergyRecorder(
          workout: resumed,
          platform: platform,
          drafts: WorkoutWatchMetricsDrafts(plain.store),
          autoPoll: false,
          clock: () => plain.now,
        );
        recorders.add(recorder);
        await recorder.load();
        plain.now = at(63 * 60);
        platform.watchMetrics = WatchMetricsReading(
          sessionId: seeded.workoutId,
          atUtc: at(63 * 60),
          activeEnergyKcal: 40,
        );

        final finished = await plain.repository.finishWorkout(
          seeded.workoutId,
          watchEnergyKcal: await recorder.energyForFinish(),
        );

        expect(
          finished.energy,
          const UnitEnergyValue(energyKcal: 40, method: UnitEnergyMethod.watch),
        );
      },
    );
  });

  group('ActiveWorkoutController', () {
    late ActiveWorkoutController controller;
    late CardioPreferences preferences;

    setUp(() async {
      preferences = CardioPreferences(store: harness.store);
      controller = ActiveWorkoutController(
        harness.repository,
        heartRateRecorders: WorkoutHeartRateRecorderFactory(
          platform: platform,
          drafts: WorkoutHeartRateDrafts(harness.store),
          preferences: preferences,
          clock: () => harness.now,
        ),
        watchEnergyRecorders: WorkoutWatchEnergyRecorderFactory(
          platform: platform,
          drafts: drafts,
          autoPoll: false,
          clock: () => harness.now,
        ),
      );
    });

    tearDown(() => controller.dispose());

    test('zählt unabhängig vom Pulsschalter und speichert „watch“', () async {
      await preferences.writeStrengthHeartRate(false);
      await controller.load();
      await pumpEventQueue();
      expect(controller.watchEnergyFor(workout.workoutId), isNotNull);

      watchReports(600, 90);
      final kcal = await controller.watchEnergyForFinish(workout.workoutId);
      final finished = await harness.repository.finishWorkout(
        workout.workoutId,
        heartRate: await controller.heartRateForFinish(workout.workoutId),
        watchEnergyKcal: kcal,
      );
      await controller.load();
      await pumpEventQueue();

      expect(finished.heartRate, isNull);
      expect(finished.energy.energyKcal, 90);
      expect(finished.energy.method, UnitEnergyMethod.watch);
      expect(controller.watchEnergyFor(workout.workoutId), isNull);
      expect(await drafts.read(), isNull);
    });

    test('„Beenden“ im Trainingsscreen speichert die Uhrenergie', () async {
      await controller.load();
      await pumpEventQueue();
      final model = WorkoutViewModel(
        repository: harness.repository,
        activeWorkout: controller,
        workoutId: workout.workoutId,
      );
      addTearDown(model.dispose);
      await model.load();
      watchReports(58 * 60, 239.6);

      final outcome = await model.requestFinish();

      expect(outcome, WorkoutFinishOutcome.finished);
      final stored = await harness.repository.readWorkout(workout.workoutId);
      expect(
        stored!.energy,
        const UnitEnergyValue(energyKcal: 240, method: UnitEnergyMethod.watch),
      );
    });

    test('ein Zwischenstand ohne aktives Training wird verworfen', () async {
      await harness.repository.deleteWorkout(workout.workoutId);
      await drafts.write((
        workoutId: workout.workoutId,
        metrics: WatchMetrics.start(start, energyKcal: 10),
        keepEnergy: false,
      ));

      await controller.load();
      await pumpEventQueue();

      expect(await drafts.read(), isNull);
    });
  });
}
