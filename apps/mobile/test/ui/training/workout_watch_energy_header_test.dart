import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/training/workout_watch_metrics_drafts.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/data/services/platform/watch_platform.dart';
import 'package:gainer_mobile/domain/models/training/watch_metrics.dart';
import 'package:gainer_mobile/ui/features/training/active_workout_controller.dart';
import 'package:gainer_mobile/ui/features/training/workout_heart_rate_text.dart';
import 'package:gainer_mobile/ui/features/training/workout_screen.dart';
import 'package:gainer_mobile/ui/features/training/workout_watch_energy_recorder.dart';

import '../cardio/cardio_test_support.dart'
    show CardioHarness, FakeHeartRate, phoneSize;
import 'training_test_support.dart';

/// Energie der Apple Watch im Kopf des laufenden Trainings (#831).
void main() {
  // Training und Cardio haben je eine eigene Datenbank.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('WorkoutHeartRateText mit Uhrenergie', () {
    final now = DateTime.utc(2026, 12, 10, 12);
    late FakeHeartRate platform;
    late ValueNotifier<double?> energy;

    setUp(() {
      platform = FakeHeartRate()
        ..sensorId = appleWatchSensorId
        ..latestBpm = 118
        ..latestAt = now;
      energy = ValueNotifier(164.4);
    });

    tearDown(() => energy.dispose());

    Future<void> pump(WidgetTester tester) async {
      await tester.pumpWidget(
        CupertinoApp(
          home: Center(
            child: WorkoutHeartRateText(
              platform: platform,
              energyKcal: energy,
              now: () => now,
            ),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('mit Uhr stehen Puls und Energie nebeneinander', (
      tester,
    ) async {
      await pump(tester);

      expect(find.text('118 bpm · 164 kcal'), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          'Puls 118 Schläge pro Minute, Energie 164 Kilokalorien',
        ),
        findsOneWidget,
      );
    });

    testWidgets('ist die Uhr nicht verbunden, bleibt die Energie', (
      tester,
    ) async {
      platform.connection = HeartRateConnectionState.idle;
      await pump(tester);

      expect(find.text('164 kcal'), findsOneWidget);
      expect(find.textContaining('bpm'), findsNothing);
      expect(find.byKey(const ValueKey('workout-heart-rate')), findsNothing);
      expect(find.bySemanticsLabel('Energie 164 Kilokalorien'), findsOneWidget);
    });

    testWidgets('folgt der gezählten Energie', (tester) async {
      await pump(tester);
      energy.value = 170;
      await tester.pump();

      expect(find.text('118 bpm · 170 kcal'), findsOneWidget);
    });

    testWidgets('ohne Uhrenergie bleibt der Puls allein', (tester) async {
      energy.value = null;
      await pump(tester);

      expect(find.text('118 bpm'), findsOneWidget);
      expect(find.textContaining('kcal'), findsNothing);
    });
  });

  group('Kopf des Trainingsscreens', () {
    late TrainingHarness training;
    late CardioHarness cardio;
    late ActiveWorkoutController active;

    setUp(() async {
      final now = DateTime.now().toUtc();
      training = await TrainingHarness.create(now: now);
      cardio = await CardioHarness.create(now: now);
      active = ActiveWorkoutController(
        training.repository,
        watchEnergyRecorders: WorkoutWatchEnergyRecorderFactory(
          platform: cardio.platform,
          drafts: WorkoutWatchMetricsDrafts(training.store),
          autoPoll: false,
        ),
      )..cardio = cardio.feature;
    });

    tearDown(() async {
      active.dispose();
      await cardio.dispose();
      await training.dispose();
    });

    Future<void> open(
      WidgetTester tester, {
      double textScale = 1,
      double? kcal,
    }) async {
      phoneSize(tester);
      final workout = await tester.runAsync(() async {
        final started = await training.repository.startEmpty(title: 'Push B');
        cardio.platform.watchMetrics = kcal == null
            ? null
            : WatchMetricsReading(
                sessionId: started.workoutId,
                atUtc: DateTime.now().toUtc(),
                activeEnergyKcal: kcal,
              );
        await active.load();
        await active.watchEnergyForFinish(started.workoutId);
        return started;
      });
      await tester.pumpWidget(
        trainingTestApp(
          textScale: textScale,
          home: WorkoutScreen(
            repository: training.repository,
            activeWorkout: active,
            workoutId: workout!.workoutId,
          ),
        ),
      );
      await settle(tester);
      await tester.pump(const Duration(seconds: 1));
    }

    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('Uhr mit Energie bei Textgröße $scale ohne Überlauf', (
        tester,
      ) async {
        cardio.platform
          ..sensorId = appleWatchSensorId
          ..latestBpm = 118
          ..latestAt = DateTime.now().toUtc();
        await open(tester, textScale: scale, kcal: 1164.2);

        expect(find.text('118 bpm · 1.164 kcal'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('mit Gurt bleibt der Kopf ohne Energie', (tester) async {
      cardio.platform
        ..latestBpm = 128
        ..latestAt = DateTime.now().toUtc();
      await open(tester);

      expect(find.text('128 bpm'), findsOneWidget);
      expect(find.textContaining('kcal'), findsNothing);
    });
  });
}
