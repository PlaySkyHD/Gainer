import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/timer/rest_timer_state.dart';
import 'package:gainer_mobile/ui/features/training/rest_timer_bar.dart';
import 'package:gainer_mobile/ui/features/training/rest_timer_sheet.dart';

import 'rest_timer_test_support.dart';
import 'training_test_support.dart';

void main() {
  testWidgets('Leiste zeigt im Bereit-Zustand 03:00', (tester) {
    return runRestTimerTest((fixture) async {
      final controller = fixture.controllerFor();
      await controller.load();
      await tester.pumpWidget(
        trainingTestApp(
          home: Align(
            alignment: Alignment.bottomCenter,
            child: RestTimerBar(controller: controller),
          ),
        ),
      );

      expect(find.text('03:00'), findsOneWidget);
      expect(find.byIcon(CupertinoIcons.play_fill), findsOneWidget);
    });
  });

  testWidgets('laufender Timer zeigt Stopp-Symbol und Restzeit', (tester) {
    return runRestTimerTest((fixture) async {
      final controller = fixture.controllerFor();
      await controller.load();
      await controller.start();
      await advanceRestTimer(tester, fixture.clock, 30);
      await tester.pumpWidget(
        trainingTestApp(
          home: Align(
            alignment: Alignment.bottomCenter,
            child: RestTimerBar(controller: controller),
          ),
        ),
      );

      expect(find.text('02:30'), findsOneWidget);
      expect(find.byIcon(CupertinoIcons.stop_fill), findsOneWidget);
    });
  });

  testWidgets('Trainingszeit steht links, solange kein Timer läuft', (tester) {
    return runRestTimerTest((fixture) async {
      final controller = fixture.controllerFor();
      await controller.load();
      await tester.pumpWidget(
        trainingTestApp(
          home: Align(
            alignment: Alignment.bottomCenter,
            child: RestTimerBar(
              controller: controller,
              trainingStartedAtUtc: restTimerStart.subtract(
                const Duration(minutes: 12, seconds: 5),
              ),
            ),
          ),
        ),
      );

      expect(find.text('12:05'), findsOneWidget);
    });
  });

  testWidgets('Antippen der Leiste öffnet die große Ansicht', (tester) {
    return runRestTimerTest((fixture) async {
      final controller = fixture.controllerFor();
      await controller.load();
      await tester.pumpWidget(
        trainingTestApp(
          home: Align(
            alignment: Alignment.bottomCenter,
            child: RestTimerBar(controller: controller),
          ),
        ),
      );

      await tester.tap(find.text('03:00'));
      await tester.pumpAndSettle();

      expect(find.text('+15 s'), findsOneWidget);
      expect(find.text('Pausentimer'), findsOneWidget);
    });
  });

  testWidgets('große Ansicht: +15s verlängert, Shortcut startet sofort', (
    tester,
  ) {
    return runRestTimerTest((fixture) async {
      final controller = fixture.controllerFor();
      await controller.load();
      await tester.pumpWidget(
        trainingTestApp(
          home: Align(
            alignment: Alignment.bottomCenter,
            child: RestTimerSheet(controller: controller),
          ),
        ),
      );

      await tester.tap(find.text('+15 s'));
      await tester.pump();
      expect(controller.remainingSeconds, 195);

      await tester.tap(find.text('02:00'));
      await tester.pump();
      expect(controller.remainingSeconds, 120);
      expect(controller.phase, RestTimerPhase.running);
    });
  });

  testWidgets('X in der großen Ansicht beendet den Timer', (tester) {
    return runRestTimerTest((fixture) async {
      final controller = fixture.controllerFor();
      await controller.load();
      await controller.start();
      await tester.pumpWidget(
        trainingTestApp(
          home: Builder(
            builder: (context) => CupertinoButton(
              onPressed: () => showRestTimerSheet(context, controller),
              child: const Text('Öffnen'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Öffnen'));
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Timer schließen'));
      await tester.pumpAndSettle();

      expect(controller.phase, RestTimerPhase.ready);
      expect(find.text('+15 s'), findsNothing);
    });
  });

  for (final scale in [1.3, 2.0]) {
    testWidgets('große Ansicht läuft bei Textgröße $scale nicht über', (
      tester,
    ) {
      return runRestTimerTest((fixture) async {
        tester.view.physicalSize = const Size(320, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final controller = fixture.controllerFor();
        await controller.load();
        await tester.pumpWidget(
          trainingTestApp(
            textScale: scale,
            home: Align(
              alignment: Alignment.bottomCenter,
              child: RestTimerSheet(controller: controller),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('03:00'), findsWidgets);
        expect(find.text('+15 s'), findsOneWidget);
        expect(find.text('−15 s'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    });
  }

  testWidgets('Wischen nach unten minimiert, der Timer läuft weiter', (tester) {
    return runRestTimerTest((fixture) async {
      final controller = fixture.controllerFor();
      await controller.load();
      await controller.start();
      await tester.pumpWidget(
        trainingTestApp(
          home: Builder(
            builder: (context) => CupertinoButton(
              onPressed: () => showRestTimerSheet(context, controller),
              child: const Text('Öffnen'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Öffnen'));
      await tester.pumpAndSettle();

      // Ein kurzer, langsamer Zug federt zurück.
      await tester.timedDrag(
        find.text('+15 s'),
        const Offset(0, 30),
        const Duration(milliseconds: 600),
      );
      await tester.pumpAndSettle();
      expect(find.text('+15 s'), findsOneWidget);

      await tester.fling(find.text('+15 s'), const Offset(0, 300), 1500);
      await tester.pumpAndSettle();

      expect(find.text('+15 s'), findsNothing);
      expect(controller.phase, RestTimerPhase.running);
    });
  });
}
