import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_draft.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_detail_screen.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_live_screen.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_zone_bar.dart';

import '../core/kennung_finder.dart';
import '../training/training_test_support.dart';
import 'cardio_test_support.dart';

void main() {
  late CardioHarness harness;
  final t0 = DateTime.utc(2026, 10, 18, 10);

  setUp(() async {
    harness = await CardioHarness.create(now: t0);
  });

  tearDown(() async => harness.dispose());

  /// Startet eine Einheit mit Zielbereich 125–140 und liest den Puls [bpm].
  Future<void> startRunning(
    WidgetTester tester, {
    int? bpm,
    Duration after = const Duration(seconds: 90),
  }) async {
    await tester.runAsync(() async {
      await harness.controller.start(
        zone: const CardioTargetZone(lowBpm: 125, highBpm: 140),
      );
      harness.now = t0.add(after);
      harness.platform.latestBpm = bpm;
      harness.platform.latestAt = harness.now;
      await harness.controller.poll();
    });
  }

  Future<void> openLive(WidgetTester tester, {double textScale = 1}) async {
    phoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        textScale: textScale,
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

  String stateLabel(WidgetTester tester) => tester
      .widget<Text>(find.byKey(const ValueKey('cardio-live-state')))
      .data!;

  testWidgets('der Status folgt dem Puls: zu hoch, dann zu niedrig', (
    tester,
  ) async {
    await startRunning(tester, bpm: 150);
    await openLive(tester);
    expect(stateLabel(tester), 'Zu hoch');

    harness.platform.latestBpm = 100;
    harness.platform.latestAt = harness.now;
    await tester.runAsync(harness.controller.poll);
    await tester.pump();
    expect(stateLabel(tester), 'Zu niedrig');
    expect(find.text('100'), findsOneWidget);
  });

  testWidgets('ohne Zielbereich kein Zonenbalken', (tester) async {
    await tester.runAsync(() async {
      await harness.controller.start();
      harness.now = t0.add(const Duration(seconds: 90));
      harness.platform.latestBpm = 130;
      harness.platform.latestAt = harness.now;
      await harness.controller.poll();
    });
    await openLive(tester);

    expect(find.text('Kein Zielbereich'), findsOneWidget);
    expect(find.byType(CardioZoneBar), findsNothing);
  });

  testWidgets('ohne Signal steht ein Strich und „Kein Signal“', (tester) async {
    await startRunning(tester);
    await openLive(tester);

    expect(find.text('–'), findsWidgets);
    expect(stateLabel(tester), 'Kein Signal');
  });

  testWidgets('ohne Gurt steht „Kein Gurt“ und der Hinweis', (tester) async {
    harness.platform
      ..hasSensor = false
      ..connection = HeartRateConnectionState.idle;
    await startRunning(tester);
    await openLive(tester);

    expect(stateLabel(tester), 'Kein Gurt');
    expect(find.text('Kein Gurt'), findsWidgets);
    expect(find.text('Es wird kein Puls erfasst.'), findsOneWidget);
  });

  testWidgets('die Dauer läuft jede Sekunde weiter', (tester) async {
    await startRunning(tester, bpm: 130, after: const Duration(seconds: 10));
    await openLive(tester);
    expect(find.text('0:10'), findsOneWidget);

    harness.now = t0.add(const Duration(seconds: 12));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('0:12'), findsOneWidget);
  });

  testWidgets('Zielbereich ändern gilt sofort', (tester) async {
    await startRunning(tester, bpm: 130);
    await openLive(tester);

    await tester.tap(find.byKey(const ValueKey('cardio-live-zone')));
    await pumpUi(tester);
    expect(find.text('Zielbereich ändern'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('cardio-zone-high')),
      '150',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('cardio-zone-save')));
    await pumpUi(tester);

    expect(harness.controller.active!.targetZone!.highBpm, 150);
    expect(find.text('125–150 bpm'), findsOneWidget);
    expect(harness.platform.updated.single.zoneHighBpm, 150);
  });

  testWidgets('unter 60 s fragt Beenden nach Verwerfen oder Speichern', (
    tester,
  ) async {
    await startRunning(tester, bpm: 130, after: const Duration(seconds: 40));
    await openLive(tester);

    await tester.tap(find.byKey(const ValueKey('cardio-finish')));
    await pumpUi(tester);
    expect(find.text('Sehr kurze Einheit'), findsOneWidget);
    expect(inDialog('Speichern'), findsOneWidget);
    expect(inDialog('Verwerfen'), findsOneWidget);
    expect(inDialog('Abbrechen'), findsOneWidget);

    await tester.tap(inDialog('Abbrechen'));
    await pumpUi(tester);
    expect(harness.controller.isRunning, isTrue);

    await tester.tap(find.byKey(const ValueKey('cardio-finish')));
    await pumpUi(tester);
    await tester.tap(inDialog('Verwerfen'));
    await pumpUi(tester);
    await pumpUi(tester);
    expect(harness.controller.isRunning, isFalse);
    expect(find.byType(CardioLiveScreen), findsNothing);
    expect(await tester.runAsync(harness.repository.readSessions), isEmpty);
  });

  testWidgets('kurze Einheit lässt sich speichern und öffnet das Detail', (
    tester,
  ) async {
    await startRunning(tester, bpm: 130, after: const Duration(seconds: 40));
    await openLive(tester);

    await tester.tap(find.byKey(const ValueKey('cardio-finish')));
    await pumpUi(tester);
    await tester.tap(inDialog('Speichern'));
    await pumpUi(tester);

    expect(find.byType(CardioDetailScreen), findsOneWidget);
    final saved = await tester.runAsync(harness.repository.readSessions);
    expect(saved, hasLength(1));
  });

  testWidgets('ab 60 s bestätigt Beenden und öffnet das Detail', (
    tester,
  ) async {
    await startRunning(tester, bpm: 130, after: const Duration(minutes: 5));
    await openLive(tester);

    await tester.tap(find.byKey(const ValueKey('cardio-finish')));
    await pumpUi(tester);
    expect(find.text('Einheit beenden?'), findsOneWidget);
    expect(inDialog('Verwerfen'), findsOneWidget);
    await tester.tap(inDialog('Beenden'));
    await pumpUi(tester);

    expect(harness.controller.isRunning, isFalse);
    expect(find.byType(CardioDetailScreen), findsOneWidget);
    expect(findKennung('Kennzahlen'), findsOneWidget);
  });

  testWidgets('ab 60 s verwirft erst eine zweite Bestätigung', (tester) async {
    await startRunning(tester, bpm: 130, after: const Duration(minutes: 5));
    await openLive(tester);

    // Abbrechen in der Rückfrage lässt die Einheit laufen.
    await tester.tap(find.byKey(const ValueKey('cardio-finish')));
    await pumpUi(tester);
    await tester.tap(inDialog('Verwerfen'));
    await pumpUi(tester);
    expect(find.text('Einheit verwerfen?'), findsOneWidget);
    expect(find.text('Die Daten gehen verloren.'), findsOneWidget);
    await tester.tap(inDialog('Abbrechen'));
    await pumpUi(tester);
    expect(harness.controller.isRunning, isTrue);
    expect(find.byType(CardioLiveScreen), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('cardio-finish')));
    await pumpUi(tester);
    await tester.tap(inDialog('Verwerfen'));
    await pumpUi(tester);
    await tester.tap(inDialog('Verwerfen'));
    await pumpUi(tester);
    await pumpUi(tester);

    expect(harness.controller.isRunning, isFalse);
    expect(find.byType(CardioLiveScreen), findsNothing);
    expect(await tester.runAsync(harness.repository.readSessions), isEmpty);
    expect(await tester.runAsync(harness.repository.readDraft), isNull);
  });

  testWidgets('eine schon gespeicherte Einheit lässt sich beenden', (
    tester,
  ) async {
    await startRunning(tester, bpm: 130, after: const Duration(minutes: 5));
    // Ein früherer Versuch hat gespeichert, aber den Entwurf nicht gelöscht.
    await tester.runAsync(() async {
      final draft = harness.controller.active!;
      await harness.repository.saveFinished(
        CardioSession(
          sessionId: draft.sessionId,
          startedAtUtc: draft.startedAtUtc,
          endedAtUtc: harness.now,
          heartRateBpm: const [],
          rrIntervalsMs: const [],
          createdAtUtc: harness.now,
          updatedAtUtc: harness.now,
        ),
      );
    });
    await openLive(tester);

    await tester.tap(find.byKey(const ValueKey('cardio-finish')));
    await pumpUi(tester);
    await tester.tap(inDialog('Beenden'));
    await pumpUi(tester);

    expect(
      find.text('Die Einheit konnte nicht gespeichert werden.'),
      findsNothing,
    );
    expect(harness.controller.isRunning, isFalse);
    expect(find.byType(CardioDetailScreen), findsOneWidget);
    expect(await tester.runAsync(harness.repository.readDraft), isNull);
  });

  testWidgets('eine inzwischen gelöschte Einheit erklärt und schließt', (
    tester,
  ) async {
    await startRunning(tester, bpm: 130, after: const Duration(minutes: 5));
    await tester.runAsync(() async {
      final draft = harness.controller.active!;
      await saveSyncedThenDelete(
        harness.repository,
        CardioSession(
          sessionId: draft.sessionId,
          startedAtUtc: draft.startedAtUtc,
          endedAtUtc: harness.now,
          heartRateBpm: const [],
          rrIntervalsMs: const [],
          createdAtUtc: harness.now,
          updatedAtUtc: harness.now,
        ),
      );
    });
    await openLive(tester);

    await tester.tap(find.byKey(const ValueKey('cardio-finish')));
    await pumpUi(tester);
    await tester.tap(inDialog('Beenden'));
    await pumpUi(tester);

    expect(find.text('Einheit gelöscht'), findsOneWidget);
    expect(find.byType(CardioLiveScreen), findsOneWidget);
    await tester.tap(inDialog('OK'));
    await pumpUi(tester);
    await pumpUi(tester);

    expect(find.byType(CardioLiveScreen), findsNothing);
    expect(find.byType(CardioDetailScreen), findsNothing);
    expect(harness.controller.isRunning, isFalse);
    expect(await tester.runAsync(harness.repository.readDraft), isNull);
    expect(await tester.runAsync(harness.repository.readSessions), isEmpty);
  });

  testWidgets('Live-Aktivitäten aus: Hinweis mit Weg in die Einstellungen', (
    tester,
  ) async {
    var opened = 0;
    harness.controller.openSettings = () async => opened++;
    harness.platform.liveActivity = CardioLiveActivityState.disabled;
    await startRunning(tester, bpm: 130);
    await openLive(tester);

    expect(find.text('Live-Aktivitäten sind aus'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey('cardio-live-activities-settings')),
    );
    await pumpUi(tester);
    expect(opened, 1);

    harness.platform.liveActivity = CardioLiveActivityState.running;
    await tester.runAsync(harness.controller.poll);
    await tester.pump();
    expect(find.text('Live-Aktivitäten sind aus'), findsNothing);
  });

  group('Erholung', () {
    final end = t0.add(const Duration(minutes: 5));

    /// Läuft 5 min mit Puls 152 und beendet die Einheit über die Oberfläche.
    Future<void> finishWithSignal(WidgetTester tester) async {
      await startRunning(tester, bpm: 152, after: const Duration(minutes: 5));
      await tester.runAsync(() async {
        harness.platform.samples.add(
          CardioSample(
            sequence: 1,
            atUtc: end.subtract(const Duration(seconds: 3)),
            bpm: 152,
          ),
        );
        await harness.controller.poll();
      });
      await openLive(tester);
      await tester.tap(find.byKey(const ValueKey('cardio-finish')));
      await pumpUi(tester);
      await tester.tap(inDialog('Beenden'));
      await pumpUi(tester);
    }

    testWidgets('nach dem Beenden zählt die Erholung 60 s herunter; nach '
        '65 s öffnet sich die Einheit mit dem Pulsabfall', (tester) async {
      await finishWithSignal(tester);

      expect(harness.controller.isRecovering, isTrue);
      expect(find.byType(CardioDetailScreen), findsNothing);
      expect(findKennung('Erholung'), findsOneWidget);
      expect(find.text('1:00'), findsOneWidget);
      expect(find.text('152'), findsOneWidget);
      expect(find.text('Überspringen'), findsOneWidget);

      harness.now = end.add(const Duration(seconds: 18));
      harness.platform.latestBpm = 140;
      harness.platform.latestAt = harness.now;
      await tester.runAsync(harness.controller.poll);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('0:42'), findsOneWidget);
      expect(find.text('140'), findsOneWidget);
      expect(tester.takeException(), isNull);

      harness.platform.samples.add(
        CardioSample(
          sequence: 2,
          atUtc: end.add(const Duration(seconds: 58)),
          bpm: 124,
        ),
      );
      harness.now = end.add(const Duration(seconds: 66));
      await tester.runAsync(harness.controller.poll);
      await tester.pump(const Duration(seconds: 1));
      await pumpUi(tester);
      await pumpUi(tester);

      expect(find.byType(CardioDetailScreen), findsOneWidget);
      expect(find.text('Erholung'), findsOneWidget);
      expect(find.text('−28 bpm in 1 min'), findsOneWidget);
    });

    testWidgets('Überspringen öffnet die Einheit ohne Erholungswerte', (
      tester,
    ) async {
      await finishWithSignal(tester);
      await tester.tap(find.byKey(const ValueKey('cardio-recovery-skip')));
      await pumpUi(tester);
      await pumpUi(tester);

      expect(harness.controller.isRecovering, isFalse);
      expect(find.byType(CardioDetailScreen), findsOneWidget);
      expect(find.text('Erholung'), findsNothing);
      final saved = await tester.runAsync(harness.repository.readSessions);
      expect(saved!.single.recoveryDropBpm, isNull);
    });
  });

  // Über eine Stunde und mit dem Hinweis auf ausgeschaltete
  // Live-Aktivitäten; sonst prüft cardio_overflow_test.dart.
  testWidgets('Live-Ansicht nach einer Stunde mit Hinweis auf '
      'Live-Aktivitäten bei Textgröße 2 läuft nicht über', (tester) async {
    harness.controller.openSettings = () async {};
    harness.platform.liveActivity = CardioLiveActivityState.disabled;
    await startRunning(tester, bpm: 188, after: const Duration(hours: 1));
    await openLive(tester, textScale: 2);

    await scrollIntoView(
      tester,
      find.byKey(const ValueKey('cardio-live-activities-settings')),
    );
    expect(
      find.byKey(const ValueKey('cardio-live-activities-settings')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
