import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/training/training_preferences.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/training/watch_metrics.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_session_controller.dart';

import 'cardio_test_support.dart';

/// Energie und Distanz der Apple Watch in Cardio-Einheiten (#831).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final t0 = DateTime.utc(2026, 10, 18, 10);
  late CardioHarness harness;

  setUp(() async => harness = await CardioHarness.create(now: t0));
  tearDown(() async => harness.dispose());

  /// Stand der Uhr nach [seconds] ab Start; die Zeit des iPhones folgt ihm.
  Future<void> watchReports(
    String sessionId,
    int seconds, {
    double? kcal,
    double? meters,
  }) async {
    final at = t0.add(Duration(seconds: seconds));
    harness.now = at;
    harness.platform.watchMetrics = WatchMetricsReading(
      sessionId: sessionId,
      atUtc: at,
      activeEnergyKcal: kcal,
      distanceMeters: meters,
    );
    await harness.controller.poll();
  }

  test('Laufen mit Uhr speichert 212 kcal „watch“ und 3,421 km', () async {
    final draft = await harness.controller.start(
      activityType: CardioActivityType.running,
    );
    await watchReports(draft.sessionId, 600, kcal: 100, meters: 1600);
    await watchReports(draft.sessionId, 1200, kcal: 211.6, meters: 3421.4);

    expect(harness.controller.liveWatchMetrics?.energyKcal, 211.6);
    final session = await harness.controller.finish();

    expect(session.energyKcal, 212);
    expect(session.energyMethod, UnitEnergyMethod.watch);
    expect(session.energyAlgorithm, isNull);
    expect(session.distanceKm, 3.421);
  });

  test('Rudern ohne Distanz der Uhr speichert keine Distanz', () async {
    final draft = await harness.controller.start(
      activityType: CardioActivityType.rowing,
    );
    await watchReports(draft.sessionId, 900, kcal: 150);

    final session = await harness.controller.finish();

    expect(session.energyKcal, 150);
    expect(session.energyMethod, UnitEnergyMethod.watch);
    expect(session.distanceKm, isNull);
  });

  test('Stände einer fremden Einheit zählen nicht', () async {
    await harness.controller.start();
    await watchReports('c0', 600, kcal: 80, meters: 1000);

    expect(harness.controller.liveWatchMetrics, isNull);
    final session = await harness.controller.finish();

    expect(session.energyKcal, isNull);
    expect(session.energyMethod, isNull);
    expect(session.distanceKm, isNull);
  });

  test('Pause zählt nicht: 120 kcal und 1,5 km', () async {
    final draft = await harness.controller.start(
      activityType: CardioActivityType.running,
    );
    await watchReports(draft.sessionId, 600, kcal: 80, meters: 1000);
    await harness.controller.pause();
    // In der Pause misst die Uhr 15 kcal und 0,5 km mehr; das zählt nicht.
    await watchReports(draft.sessionId, 900, kcal: 95, meters: 1500);
    expect(harness.controller.liveWatchMetrics?.energyKcal, 80);
    await harness.controller.resume();
    await watchReports(draft.sessionId, 1200, kcal: 135, meters: 2000);

    final session = await harness.controller.finish();

    expect(session.energyKcal, 120);
    expect(session.distanceKm, 1.5);
  });

  test('Ist die Uhr am Ende nicht erreichbar, gilt der letzte Stand', () async {
    final draft = await harness.controller.start();
    await watchReports(draft.sessionId, 1200, kcal: 212);
    harness.platform.watchMetrics = null;
    harness.now = t0.add(const Duration(minutes: 25));

    final session = await harness.controller.finish();

    expect(session.energyKcal, 212);
  });

  test('Nach einem App-Neustart zählt der Entwurf weiter: 140 kcal', () async {
    final draft = await harness.controller.start();
    // Sichert den Entwurf, weil das Intervall seit dem Start vorbei ist.
    await watchReports(draft.sessionId, 600, kcal: 120);

    // Neue Instanz wie nach einem Neustart der App.
    final restarted = CardioSessionController(
      repository: harness.repository,
      platform: harness.platform,
      notifications: FakeNotifications(),
      trainingPreferences: TrainingPreferences(store: harness.store),
      autoPoll: false,
      clock: () => harness.now,
    );
    addTearDown(restarted.dispose);
    await restarted.load();
    expect(restarted.liveWatchMetrics?.energyKcal, 120);
    final at = t0.add(const Duration(seconds: 700));
    harness.now = at;
    harness.platform.watchMetrics = WatchMetricsReading(
      sessionId: draft.sessionId,
      atUtc: at,
      activeEnergyKcal: 140,
    );
    await restarted.poll();

    final session = await restarted.finish();

    expect(session.energyKcal, 140);
    expect(session.energyMethod, UnitEnergyMethod.watch);
  });

  test('Ohne Uhrwerte bleibt das Speichern unverändert', () async {
    await harness.controller.start();
    harness.now = t0.add(const Duration(minutes: 10));

    final session = await harness.controller.finish();

    expect(harness.controller.liveWatchMetrics, isNull);
    expect(session.energyKcal, isNull);
    expect(session.distanceKm, isNull);
  });
}
