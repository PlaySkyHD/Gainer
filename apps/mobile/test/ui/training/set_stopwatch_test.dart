import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/features/training/set_stopwatch_controller.dart';
import 'package:gainer_mobile/ui/features/training/set_stopwatch_sheet.dart';

import 'training_test_support.dart';

/// Stoppuhr eines Satzes auf Zeit (#1189).
void main() {
  var now = DateTime.utc(2026, 12, 25, 12);
  var signals = 0;

  SetStopwatchController controller({int? target}) {
    now = DateTime.utc(2026, 12, 25, 12);
    signals = 0;
    final created = SetStopwatchController(
      targetSeconds: target,
      clock: () => now,
      onTarget: () async => signals++,
    );
    addTearDown(created.dispose);
    return created;
  }

  void advance(int seconds) => now = now.add(Duration(seconds: seconds));

  group('Controller', () {
    setUpAll(TestWidgetsFlutterBinding.ensureInitialized);

    test('meldet das Ziel genau einmal und zählt weiter', () {
      final watch = controller(target: 45)..start();
      advance(44);
      watch.tick();
      expect((watch.elapsedSeconds, watch.isTargetReached), (44, false));
      expect(signals, 0);

      advance(1);
      watch
        ..tick()
        ..tick();
      advance(10);
      watch.tick();
      expect((watch.elapsedSeconds, watch.isTargetReached), (55, true));
      expect(signals, 1);
      watch.pause();
    });

    test('steht beim Anhalten und läuft danach weiter', () {
      final watch = controller()..start();
      advance(20);
      watch.pause();
      expect(watch.isRunning, isFalse);
      advance(100);
      expect(watch.elapsedSeconds, 20);

      watch.start();
      advance(5);
      expect(watch.elapsedSeconds, 25);
      expect(signals, 0);
      watch.pause();
    });

    test('endet an der Grenze und verliert nichts an eine Uhrumstellung', () {
      final watch = controller()..start();
      advance(9000);
      expect(watch.elapsedSeconds, 7200);
      watch.pause();

      final moved = controller()..start();
      advance(30);
      moved
        ..pause()
        ..start();
      advance(-3600);
      expect(moved.elapsedSeconds, 30);
      moved.pause();
    });
  });

  Future<SetStopwatchController> pumpSheet(
    WidgetTester tester, {
    int? target,
    double textScale = 1,
    Brightness brightness = Brightness.light,
  }) async {
    final watch = controller(target: target);
    await tester.pumpWidget(
      trainingTestApp(
        brightness: brightness,
        textScale: textScale,
        home: CupertinoPageScaffold(
          child: SafeArea(
            child: SetStopwatchSheet(
              name: 'Unterarmstütz',
              targetSeconds: target,
              controller: watch,
            ),
          ),
        ),
      ),
    );
    return watch;
  }

  testWidgets('Sheet zeigt Ziel, Zeit und übernimmt erst ab einer Sekunde', (
    tester,
  ) async {
    final watch = await pumpSheet(tester, target: 45);
    expect(find.text('Ziel 45 s'), findsOneWidget);
    expect(find.text('0 s übernehmen'), findsOneWidget);
    expect(watch.isRunning, isTrue);

    advance(45);
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Ziel erreicht'), findsOneWidget);
    expect(find.text('45 s übernehmen'), findsOneWidget);
    expect(signals, 1);

    await tester.tap(find.text('Anhalten'));
    await tester.pump();
    expect(find.text('Weiter'), findsOneWidget);
    expect(watch.isRunning, isFalse);
  });

  for (final scale in [1.3, 1.5, 2.0]) {
    testWidgets('läuft auf 320 pt bei Textgröße $scale nicht über', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(320, 568)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final watch = await pumpSheet(tester, target: 5400, textScale: scale);
      advance(3725);
      await tester.pump(const Duration(milliseconds: 250));

      expect(tester.takeException(), isNull);
      watch.pause();
    });
  }

  testWidgets('Stoppuhr mit Ziel', (tester) async {
    tester.view
      ..physicalSize = const Size(393, 520)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final watch = await pumpSheet(tester, target: 60);
    advance(38);
    await tester.pump(const Duration(milliseconds: 250));
    // Übergänge von Taste und Leiste abwarten.
    await tester.pump(const Duration(seconds: 1));
    await expectLater(
      find.byType(SetStopwatchSheet),
      matchesGoldenFile('goldens/set_stopwatch_light.png'),
    );
    watch.pause();
  }, tags: ['golden']);
}
