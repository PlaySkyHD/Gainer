import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_detail_screen.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_live_screen.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_running_card.dart';

import '../training/training_test_support.dart';
import 'cardio_test_support.dart';

/// Pause und Fortsetzen in Live-Ansicht, laufender Karte und Detail (#789).
void main() {
  late CardioHarness harness;
  final t0 = DateTime.utc(2026, 10, 18, 10);

  setUp(() async {
    harness = await CardioHarness.create(now: t0);
  });

  tearDown(() async => harness.dispose());

  Future<void> startRunning(WidgetTester tester, Duration after) async {
    await tester.runAsync(() async {
      await harness.controller.start(
        zone: const CardioTargetZone(lowBpm: 125, highBpm: 140),
      );
      harness.now = t0.add(after);
      harness.platform.latestBpm = 112;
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

  final pauseButton = find.byKey(const ValueKey('cardio-pause'));

  GainerPillButton pill(WidgetTester tester) =>
      tester.widget<GainerPillButton>(pauseButton);

  Future<void> tapPause(WidgetTester tester) async {
    await scrollIntoView(tester, pauseButton);
    await tester.tap(pauseButton);
    await pumpUi(tester);
  }

  testWidgets('Pause hält die Dauer an, Fortsetzen ist die Signaltaste', (
    tester,
  ) async {
    await startRunning(tester, const Duration(minutes: 12, seconds: 30));
    await openLive(tester);
    expect(pill(tester).label, 'Pause');
    expect(pill(tester).variant, GainerPillVariant.tonal);
    expect(pill(tester).icon, CupertinoIcons.pause_fill);

    await tapPause(tester);
    expect(harness.controller.isPaused, isTrue);
    expect(pill(tester).label, 'Fortsetzen');
    expect(pill(tester).variant, GainerPillVariant.filled);
    expect(pill(tester).icon, CupertinoIcons.play_fill);

    harness.now = t0.add(const Duration(minutes: 13, seconds: 30));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('12:30'), findsOneWidget);
    expect(find.text('Pausiert · seit 1:00'), findsOneWidget);
    expect(find.bySemanticsLabel('Pausiert seit 1:00'), findsOneWidget);

    await tapPause(tester);
    expect(harness.controller.isPaused, isFalse);
    expect(find.text('Pausiert · seit 1:00'), findsNothing);
    harness.now = t0.add(const Duration(minutes: 13, seconds: 35));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('12:35'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Beenden in der Pause speichert bis zum Pausenbeginn', (
    tester,
  ) async {
    await startRunning(tester, const Duration(minutes: 20));
    await openLive(tester);
    await tapPause(tester);
    harness.now = t0.add(const Duration(minutes: 23));
    await tester.pump(const Duration(seconds: 1));

    await scrollIntoView(tester, find.byKey(const ValueKey('cardio-finish')));
    await tester.tap(find.byKey(const ValueKey('cardio-finish')));
    await pumpUi(tester);
    await tester.tap(inDialog('Beenden'));
    await pumpUi(tester);

    expect(harness.controller.isRecovering, isFalse);
    expect(find.byType(CardioDetailScreen), findsOneWidget);
    final saved = (await tester.runAsync(harness.repository.readSessions))!;
    expect(saved.single.endedAtUtc, t0.add(const Duration(minutes: 20)));
    expect(saved.single.recoveryStartBpm, isNull);
  });

  for (final scale in [1.3, 2.0]) {
    testWidgets('pausiert bei Textgröße $scale ohne Überlauf', (tester) async {
      await startRunning(tester, const Duration(hours: 1));
      await tester.runAsync(harness.controller.pause);
      harness.now = t0.add(const Duration(hours: 1, minutes: 5));
      await openLive(tester, textScale: scale);
      await scrollIntoView(tester, pauseButton);
      expect(pauseButton, findsOneWidget);
      expect(find.byKey(const ValueKey('cardio-finish')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('laufende Karte zeigt „Cardio pausiert“', (tester) async {
    await startRunning(tester, const Duration(minutes: 18, seconds: 20));
    await tester.runAsync(harness.controller.pause);
    harness.now = t0.add(const Duration(minutes: 25));
    phoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        home: CupertinoPageScaffold(
          child: CardioRunningCard(session: harness.controller, onOpen: () {}),
        ),
      ),
    );
    expect(find.text('Cardio pausiert · 18:20 · 112 bpm'), findsNothing);
    // Der Puls ist älter als das Signal-Timeout; ohne ihn steht nur die Zeit.
    expect(find.text('Cardio pausiert · 18:20'), findsOneWidget);
    harness.platform.latestAt = harness.now;
    await tester.runAsync(harness.controller.poll);
    await tester.pump();
    expect(find.text('Cardio pausiert · 18:20 · 112 bpm'), findsOneWidget);
  });

  testWidgets('Detail zeigt aktive Dauer und Zeile „Pausen“', (tester) async {
    final session = (await tester.runAsync(
      () => harness.seedSession(
        start: t0,
        length: const Duration(minutes: 25),
        pauses: const [
          CardioPause(startOffsetSeconds: 600, endOffsetSeconds: 740),
        ],
      ),
    ))!;
    phoneSize(tester, height: 1400);
    await tester.pumpWidget(
      trainingTestApp(
        home: CardioDetailScreen(
          feature: harness.feature,
          sessionId: session.sessionId,
        ),
      ),
    );
    await settle(tester);

    expect(
      find.descendant(
        of: find.widgetWithText(GainerListRow, 'Dauer'),
        matching: find.text('22:40'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('cardio-detail-pauses')),
        matching: find.text('1 · 2:20'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Detail ohne Pause hat keine Zeile „Pausen“', (tester) async {
    final session = (await tester.runAsync(
      () => harness.seedSession(start: t0),
    ))!;
    phoneSize(tester, height: 1400);
    await tester.pumpWidget(
      trainingTestApp(
        home: CardioDetailScreen(
          feature: harness.feature,
          sessionId: session.sessionId,
        ),
      ),
    );
    await settle(tester);
    expect(find.byKey(const ValueKey('cardio-detail-pauses')), findsNothing);
  });

  testWidgets('scheitert das Pausieren, zeigt die Taste den Fehler und bleibt '
      'bedienbar', (tester) async {
    await startRunning(tester, const Duration(minutes: 3));
    await openLive(tester);
    harness.repository.writeDraftFailures = 1;

    await tapPause(tester);
    expect(harness.controller.isPaused, isFalse);
    expect(
      find.text('Die Einheit konnte nicht pausiert werden.'),
      findsOneWidget,
    );
    expect(pill(tester).label, 'Pause');
    expect(pill(tester).onPressed, isNotNull);

    await tapPause(tester);
    expect(harness.controller.isPaused, isTrue);
    expect(
      find.text('Die Einheit konnte nicht pausiert werden.'),
      findsNothing,
    );
  });
}
