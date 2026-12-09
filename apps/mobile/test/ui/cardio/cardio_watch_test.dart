import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/data/services/platform/watch_platform.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_draft.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_live_screen.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_session_controller.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_start_sheet.dart';

import '../../support/fake_watch_platform.dart';
import '../training/training_test_support.dart';
import 'cardio_test_support.dart';

void main() {
  // Einzelne Tests legen eine zweite Harness ohne oder mit scheiternder Uhr an.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final t0 = DateTime.utc(2026, 10, 18, 10);
  late FakeWatchPlatform watch;
  late CardioHarness harness;

  setUp(() async {
    watch = FakeWatchPlatform();
    harness = await CardioHarness.create(now: t0, watch: watch);
  });

  tearDown(() async => harness.dispose());

  /// Uhr als gemerkte Pulsquelle, wie nach einem Tipp auf „Apple Watch“.
  void watchIsSource() => harness.platform
    ..sensorId = appleWatchSensorId
    ..sensorName = appleWatchSensorName
    ..connection = HeartRateConnectionState.idle;

  Future<void> openSheet(WidgetTester tester, CardioHarness harness) async {
    phoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        home: Builder(
          builder: (context) => CupertinoPageScaffold(
            child: Center(
              child: CupertinoButton(
                onPressed: () => showCardioStartSheet(context, harness.feature),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await pumpUi(tester);
  }

  const watchRow = ValueKey('cardio-sensor-apple-watch');
  const watchHint =
      'Die Apple Watch steht zur Wahl, wenn sie gekoppelt und die '
      'Gainer-App darauf installiert ist.';

  group('Pulsquelle im Start-Sheet', () {
    testWidgets('bietet die gekoppelte Uhr an und wählt sie', (tester) async {
      await openSheet(tester, harness);

      expect(find.text('Pulsquelle'), findsOneWidget);
      expect(find.byKey(watchRow), findsOneWidget);
      expect(find.textContaining(watchHint), findsNothing);

      await tester.tap(find.byKey(watchRow));
      await pumpUi(tester);

      expect(harness.platform.connected, [appleWatchSensorId]);
      expect(find.byKey(const ValueKey('cardio-sensor-error')), findsNothing);
    });

    testWidgets('ohne bereite Uhr fehlt die Zeile und ein Hinweis nennt die '
        'Voraussetzung', (tester) async {
      watch.availability = const WatchAvailability(
        supported: true,
        paired: true,
      );
      harness.platform.hasSensor = false;
      await openSheet(tester, harness);

      expect(find.text('Pulsquelle'), findsOneWidget);
      expect(find.byKey(watchRow), findsNothing);
      expect(find.textContaining(watchHint), findsOneWidget);
      expect(find.text('Gurt suchen'), findsOneWidget);
    });

    testWidgets('gewählte Uhr zeigt ihren Zustand und bietet Gurte an', (
      tester,
    ) async {
      watchIsSource();
      await openSheet(tester, harness);

      expect(find.text(appleWatchSensorName), findsOneWidget);
      expect(find.text('Startet mit der Einheit'), findsOneWidget);
      expect(find.byKey(watchRow), findsNothing);
      expect(find.text('Gurt suchen'), findsOneWidget);
    });

    testWidgets('ohne Watch-Unterstützung bleibt die Gruppe „Gurt“', (
      tester,
    ) async {
      final plain = await CardioHarness.create(now: t0);
      addTearDown(plain.dispose);
      await openSheet(tester, plain);

      expect(find.text('Gurt'), findsOneWidget);
      expect(find.text('Pulsquelle'), findsNothing);
      expect(find.byKey(watchRow), findsNothing);
      expect(find.text('Polar H10'), findsOneWidget);
      expect(find.text('Anderen Gurt suchen'), findsOneWidget);
    });
  });

  group('Werte der Uhr', () {
    test('landen wie Gurtwerte in der Einheit', () async {
      watchIsSource();
      final controller = harness.controller;
      await controller.watch();
      expect(controller.usesWatch, isTrue);
      expect(controller.watchAvailability.isReady, isTrue);

      final draft = await controller.start();
      expect(draft.sensorId, appleWatchSensorId);
      harness.platform
        ..connection = HeartRateConnectionState.connected
        ..samples.addAll([
          // Die Uhr liefert Puls ohne RR-Intervalle.
          for (var i = 1; i <= 4; i++)
            CardioSample(
              sequence: i,
              atUtc: t0.add(Duration(seconds: 5 * i)),
              bpm: 120 + i,
            ),
        ]);
      harness.now = t0.add(const Duration(seconds: 21));
      await controller.poll();
      final session = await controller.finish();

      expect(session.heartRateBpm.where((bpm) => bpm > 0), isNotEmpty);
      expect(session.heartRateBpm.reduce((a, b) => a > b ? a : b), 124);
      expect(session.rrIntervalsMs, isEmpty);
      expect(session.sensorName, appleWatchSensorName);
      controller.stopWatching();
    });

    test('Fehler beim Lesen der Uhr gelten als keine Uhr', () async {
      final failing = await CardioHarness.create(
        now: t0,
        watch: _FailingWatch(),
      );
      addTearDown(failing.dispose);
      await failing.controller.refreshWatchAvailability();
      expect(failing.controller.watchAvailability.isReady, isFalse);
    });
  });

  group('Beenden von der Uhr in der Live-Ansicht', () {
    Future<void> openLive(WidgetTester tester) async {
      phoneSize(tester);
      await tester.pumpWidget(
        trainingTestApp(
          home: Builder(
            builder: (context) => CupertinoPageScaffold(
              child: Center(
                child: CupertinoButton(
                  onPressed: () => openCardioLive(context, harness.feature),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await pumpUi(tester);
    }

    testWidgets('unter 60 s stellt die Live-Ansicht die übliche Frage', (
      tester,
    ) async {
      final draft = await tester.runAsync(harness.controller.start);
      harness.now = t0.add(const Duration(seconds: 30));
      await openLive(tester);

      final result = await tester.runAsync(
        () => harness.controller.endFromWatch(draft!.sessionId),
      );
      await pumpUi(tester);

      expect(result, CardioWatchEndResult.askOnPhone);
      expect(find.text('Sehr kurze Einheit'), findsOneWidget);
      expect(inDialog('Verwerfen'), findsOneWidget);
      expect(inDialog('Speichern'), findsOneWidget);

      await tester.tap(inDialog('Abbrechen'));
      await pumpUi(tester);
      expect(harness.controller.isRunning, isTrue);
      expect(find.text('Sehr kurze Einheit'), findsNothing);
    });

    testWidgets('ab 60 s speichert die Uhr und die Ansicht folgt der '
        'Erholung', (tester) async {
      final end = t0.add(const Duration(minutes: 5));
      final draft = await tester.runAsync(harness.controller.start);
      harness.now = end;
      harness.platform.samples.add(
        CardioSample(
          sequence: 1,
          atUtc: end.subtract(const Duration(seconds: 3)),
          bpm: 152,
        ),
      );
      harness.platform
        ..latestBpm = 152
        ..latestAt = end;
      await tester.runAsync(harness.controller.poll);
      await openLive(tester);

      final result = await tester.runAsync(
        () => harness.controller.endFromWatch(draft!.sessionId),
      );
      await pumpUi(tester);

      expect(result, CardioWatchEndResult.saved);
      expect(find.text('Sehr kurze Einheit'), findsNothing);
      expect(harness.controller.isRecovering, isTrue);
      expect(find.byType(CardioLiveScreen), findsOneWidget);
      expect(find.text('Überspringen'), findsOneWidget);
      final saved = await tester.runAsync(harness.repository.readSessions);
      expect(saved!.single.sessionId, draft!.sessionId);
    });
  });
}

class _FailingWatch extends FakeWatchPlatform {
  @override
  Future<WatchAvailability> readAvailability() =>
      Future.error(StateError('WatchConnectivity nicht verfügbar'));
}
