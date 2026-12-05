import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/timer/rest_timer_state.dart';
import 'package:gainer_mobile/domain/models/timer/training_rest_settings.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/training/rest_timer_bar.dart';
import 'package:gainer_mobile/ui/features/training/rest_timer_controller.dart';
import 'package:gainer_mobile/ui/features/training/rest_timer_sheet.dart';

import '../core/kennung_finder.dart';
import 'rest_timer_test_support.dart';
import 'training_test_support.dart';

void main() {
  testWidgets('Leiste zeigt im Bereit-Zustand 3:00', (tester) {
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

      expect(find.text('3:00'), findsOneWidget);
      expect(find.byIcon(CupertinoIcons.play_fill), findsOneWidget);
    });
  });

  testWidgets('laufender Timer zeigt Anhalten-Symbol und Restzeit', (tester) {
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

      expect(find.text('2:30'), findsOneWidget);
      // stop() hält nur an: ⏸ statt ■, damit es neben ✕ nicht wie ein
      // zweites Beenden aussieht.
      expect(find.byIcon(CupertinoIcons.pause_fill), findsOneWidget);
      expect(find.byIcon(CupertinoIcons.stop_fill), findsNothing);
      expect(find.bySemanticsLabel('Anhalten'), findsOneWidget);
      expect(find.bySemanticsLabel('Pause beenden'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Anhalten'));
      await tester.pump();
      expect(controller.phase, RestTimerPhase.paused);
      expect(find.byIcon(CupertinoIcons.play_fill), findsOneWidget);
      expect(find.bySemanticsLabel('Fortsetzen'), findsOneWidget);
      // Der Zustand steht als Wort über der Zahl, nicht nur als Symbol.
      expect(findKennung('Angehalten'), findsOneWidget);
      expect(findKennung('Pause · von 3:00'), findsNothing);

      await tester.tap(find.bySemanticsLabel('Fortsetzen'));
      await tester.pump();
      expect(controller.phase, RestTimerPhase.running);
    });
  });

  testWidgets(
    'große Ansicht: ⏸ hält an, ▶ setzt fort, ±15 s als Fenstertasten',
    (tester) {
      return runRestTimerTest((fixture) async {
        final controller = fixture.controllerFor();
        await controller.load();
        await controller.start();
        await tester.pumpWidget(
          trainingTestApp(
            home: Align(
              alignment: Alignment.bottomCenter,
              child: RestTimerSheet(controller: controller),
            ),
          ),
        );

        expect(find.byIcon(CupertinoIcons.stop_fill), findsNothing);
        await tester.tap(find.bySemanticsLabel('Anhalten'));
        await tester.pump();
        expect(controller.phase, RestTimerPhase.paused);
        expect(find.bySemanticsLabel('Fortsetzen'), findsOneWidget);

        final steppers = tester.widgetList<GainerStepperButton>(
          find.byType(GainerStepperButton),
        );
        expect(
          [for (final b in steppers) (b.text, b.unit, b.size)],
          [('−15 s', null, 52.0), ('+15 s', null, 52.0)],
        );
        await tester.tap(find.byKey(const ValueKey('rest-timer-sheet-extend')));
        await tester.pump();
        expect(controller.remainingSeconds, 195);
        await tester.tap(
          find.byKey(const ValueKey('rest-timer-sheet-shorten')),
        );
        await tester.pump();
        expect(controller.remainingSeconds, 180);
      });
    },
  );

  testWidgets('große Ansicht: abgelaufen sind ±15 s gesperrt', (tester) {
    return runRestTimerTest((fixture) async {
      final controller = fixture.controllerFor();
      await controller.load();
      await controller.start();
      await advanceRestTimer(tester, fixture.clock, 200);
      expect(controller.phase, RestTimerPhase.expired);
      await tester.pumpWidget(
        trainingTestApp(
          home: Align(
            alignment: Alignment.bottomCenter,
            child: RestTimerSheet(controller: controller),
          ),
        ),
      );

      expect(find.byType(GainerStepperButton), findsNWidgets(2));
      for (final button in tester.widgetList<GainerStepperButton>(
        find.byType(GainerStepperButton),
      )) {
        expect(button.onStep, isNull);
      }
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

      await tester.tap(find.text('3:00'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('rest-timer-sheet-extend')),
        findsOneWidget,
      );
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

      await tester.tap(find.byKey(const ValueKey('rest-timer-sheet-extend')));
      await tester.pump();
      expect(controller.remainingSeconds, 195);

      await tester.tap(find.text('2:00'));
      await tester.pump();
      expect(controller.remainingSeconds, 120);
      expect(controller.phase, RestTimerPhase.running);
    });
  });

  Future<void> openSheet(
    WidgetTester tester,
    RestTimerController controller,
  ) async {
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
  }

  testWidgets('laufende Pause: Kopf minimiert nur, der Timer läuft weiter', (
    tester,
  ) {
    return runRestTimerTest((fixture) async {
      final controller = fixture.controllerFor();
      await controller.load();
      await controller.start();
      await openSheet(tester, controller);

      expect(find.bySemanticsLabel('Timer schließen'), findsNothing);
      await tester.tap(find.bySemanticsLabel('Minimieren'));
      await tester.pumpAndSettle();

      expect(find.byType(RestTimerSheet), findsNothing);
      expect(controller.phase, RestTimerPhase.running);
    });
  });

  testWidgets(
    '„Pause beenden“ im Sheet beendet laufende und angehaltene Pause',
    (tester) {
      return runRestTimerTest((fixture) async {
        final controller = fixture.controllerFor();
        await controller.load();
        await controller.start();
        await openSheet(tester, controller);

        await tester.tap(find.text('Pause beenden'));
        await tester.pumpAndSettle();
        expect(controller.phase, RestTimerPhase.ready);
        expect(find.byType(RestTimerSheet), findsNothing);

        await controller.start();
        await controller.stop();
        expect(controller.phase, RestTimerPhase.paused);
        await tester.tap(find.text('Öffnen'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Pause beenden'));
        await tester.tap(find.text('Pause beenden'));
        await tester.pumpAndSettle();
        expect(controller.phase, RestTimerPhase.ready);
      });
    },
  );

  testWidgets('bereit: X schließt, „Pause beenden“ fehlt', (tester) {
    return runRestTimerTest((fixture) async {
      final controller = fixture.controllerFor();
      await controller.load();
      await openSheet(tester, controller);

      expect(find.text('Pause beenden'), findsNothing);
      await tester.tap(find.bySemanticsLabel('Timer schließen'));
      await tester.pumpAndSettle();

      expect(controller.phase, RestTimerPhase.ready);
      expect(find.byType(RestTimerSheet), findsNothing);
    });
  });

  testWidgets('abgelaufen: X setzt den Timer zurück', (tester) {
    return runRestTimerTest((fixture) async {
      final controller = fixture.controllerFor();
      await controller.load();
      await controller.start();
      await advanceRestTimer(tester, fixture.clock, 200);
      expect(controller.phase, RestTimerPhase.expired);
      await openSheet(tester, controller);

      expect(find.text('Pause beenden'), findsNothing);
      await tester.tap(find.bySemanticsLabel('Timer schließen'));
      await tester.pumpAndSettle();

      expect(controller.phase, RestTimerPhase.ready);
    });
  });

  group('„−15 s“ und „+15 s“ in der Leiste', () {
    Future<void> pumpBar(
      WidgetTester tester,
      RestTimerController controller, {
      double textScale = 1,
    }) async {
      await tester.pumpWidget(
        trainingTestApp(
          textScale: textScale,
          home: Align(
            alignment: Alignment.bottomCenter,
            child: RestTimerBar(controller: controller),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('verlängert die laufende Pause um 15 s', (tester) {
      return runRestTimerTest((fixture) async {
        final controller = fixture.controllerFor();
        await controller.load();
        await controller.start();
        await pumpBar(tester, controller);

        expect(find.bySemanticsLabel('Pause beenden'), findsOneWidget);
        await tester.tap(find.bySemanticsLabel('15 Sekunden mehr'));
        await tester.pump();

        expect(controller.remainingSeconds, 195);
        expect(controller.phase, RestTimerPhase.running);
      });
    });

    testWidgets('verlängert auch die angehaltene Pause', (tester) {
      return runRestTimerTest((fixture) async {
        final controller = fixture.controllerFor();
        await controller.load();
        await controller.start();
        await controller.stop();
        await pumpBar(tester, controller);

        await tester.tap(find.bySemanticsLabel('15 Sekunden mehr'));
        await tester.pump();

        expect(controller.remainingSeconds, 195);
      });
    });

    testWidgets('„−15 s“ steht links von „+15 s“ in gleicher Tastenform '
        'und kürzt die laufende Pause', (tester) {
      return runRestTimerTest((fixture) async {
        final controller = fixture.controllerFor();
        await controller.load();
        await controller.start();
        await pumpBar(tester, controller);

        final shorten = find.byKey(const ValueKey('rest-timer-bar-shorten'));
        final extend = find.byKey(const ValueKey('rest-timer-bar-extend'));
        expect(find.text('−15 s'), findsOneWidget);
        expect(
          tester.getRect(shorten).right,
          lessThanOrEqualTo(tester.getRect(extend).left),
        );
        expect(tester.getSize(shorten), tester.getSize(extend));
        expect(tester.getCenter(shorten).dy, tester.getCenter(extend).dy);

        await tester.tap(find.bySemanticsLabel('15 Sekunden weniger'));
        await tester.pump();

        expect(controller.remainingSeconds, 165);
        expect(controller.phase, RestTimerPhase.running);
      });
    });

    testWidgets('„−15 s“ kürzt auch die angehaltene Pause', (tester) {
      return runRestTimerTest((fixture) async {
        final controller = fixture.controllerFor();
        await controller.load();
        await controller.start();
        await controller.stop();
        await pumpBar(tester, controller);

        await tester.tap(find.bySemanticsLabel('15 Sekunden weniger'));
        await tester.pump();

        expect(controller.remainingSeconds, 165);
        expect(controller.phase, RestTimerPhase.paused);
      });
    });

    for (final paused in [false, true]) {
      testWidgets('„−15 s“ geht nie unter 0 '
          '(${paused ? 'angehalten' : 'laufend'})', (tester) {
        return runRestTimerTest((fixture) async {
          final controller = fixture.controllerFor();
          await controller.load();
          await controller.start();
          await advanceRestTimer(tester, fixture.clock, 170);
          if (paused) await controller.stop();
          await pumpBar(tester, controller);
          expect(controller.remainingSeconds, 10);

          await tester.tap(find.bySemanticsLabel('15 Sekunden weniger'));
          await tester.pump();

          expect(controller.remainingSeconds, 0);
          expect(controller.phase, RestTimerPhase.expired);
          expect(find.text('−15 s'), findsNothing);
          expect(find.text('+15 s'), findsNothing);
        });
      });
    }

    testWidgets('fehlt, wenn die Pause abgelaufen ist', (tester) {
      return runRestTimerTest((fixture) async {
        final controller = fixture.controllerFor();
        await controller.load();
        await controller.start();
        await advanceRestTimer(tester, fixture.clock, 200);
        await pumpBar(tester, controller);

        expect(controller.phase, RestTimerPhase.expired);
        expect(find.text('+15 s'), findsNothing);
        expect(find.text('−15 s'), findsNothing);
        expect(findKennung('Pause vorbei'), findsOneWidget);
        expect(find.bySemanticsLabel('Pause beenden'), findsOneWidget);
      });
    });

    for (final scale in [1.3, 1.4, 2.0]) {
      testWidgets('Leiste läuft bei Textgröße $scale nicht über', (tester) {
        return runRestTimerTest((fixture) async {
          tester.view.physicalSize = const Size(320, 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final controller = fixture.controllerFor();
          await controller.load();
          await controller.start();
          await pumpBar(tester, controller, textScale: scale);

          expect(tester.takeException(), isNull);
          expect(find.text('−15 s'), findsOneWidget);
          expect(find.text('+15 s'), findsOneWidget);
          expect(find.bySemanticsLabel('Pause beenden'), findsOneWidget);
          expect(find.text('3:00'), findsOneWidget);
          // Die Restzeit bleibt lesbar: Sie schrumpft nicht unter ihre
          // Größe bei Textgröße 1.
          expect(
            tester.getRect(find.text('3:00')).height,
            greaterThanOrEqualTo(GainerTypography.readoutXL.fontSize!),
          );
          // Alle Tasten der Leiste liegen im Bild.
          for (final key in [
            find.byKey(const ValueKey('rest-timer-bar-shorten')),
            find.byKey(const ValueKey('rest-timer-bar-extend')),
            find.bySemanticsLabel('Pause beenden'),
          ]) {
            expect(tester.getRect(key).right, lessThanOrEqualTo(320));
          }
        });
      });
    }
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

        expect(find.text('3:00'), findsWidgets);
        expect(
          find.byKey(const ValueKey('rest-timer-sheet-extend')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('rest-timer-sheet-shorten')),
          findsOneWidget,
        );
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

      final title = find.text('Pausentimer');
      // Ein kurzer, langsamer Zug federt zurück.
      await tester.timedDrag(
        title,
        const Offset(0, 30),
        const Duration(milliseconds: 600),
      );
      await tester.pumpAndSettle();
      expect(title, findsOneWidget);

      await tester.fling(title, const Offset(0, 300), 1500);
      await tester.pumpAndSettle();

      expect(title, findsNothing);
      expect(controller.phase, RestTimerPhase.running);
    });
  });

  group('Schnellstarts Aufwärmen und Normal', () {
    Finder warmupKey() =>
        find.byKey(const ValueKey('rest-timer-quick-start-warmup'));
    Finder normalKey() =>
        find.byKey(const ValueKey('rest-timer-quick-start-normal'));

    Future<RestTimerController> pumpSheet(
      WidgetTester tester,
      RestTimerFixture fixture, {
      double textScale = 1,
      double width = 390,
    }) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = fixture.controllerFor();
      await controller.load();
      await tester.pumpWidget(
        trainingTestApp(
          textScale: textScale,
          home: Align(
            alignment: Alignment.bottomCenter,
            child: RestTimerSheet(controller: controller),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return controller;
    }

    testWidgets('zeigen die Vorgaben, ein Tipp startet die Pause', (tester) {
      return runRestTimerTest((fixture) async {
        final controller = await pumpSheet(tester, fixture);

        expect(find.text('Aufwärmen · 2:00'), findsOneWidget);
        expect(find.text('Normal · 3:00'), findsOneWidget);
        // Die Gruppe steht über den freien Shortcuts.
        expect(
          tester.getRect(normalKey()).bottom,
          lessThan(tester.getTopLeft(find.text('1:00')).dy),
        );

        await tester.tap(warmupKey());
        await tester.pump();

        expect(controller.phase, RestTimerPhase.running);
        expect(controller.remainingSeconds, 120);
        expect(fixture.notifications.scheduled, hasLength(1));
        // Während die Pause läuft, sind Schnellstarts und Shortcuts weg.
        expect(warmupKey(), findsNothing);
        expect(normalKey(), findsNothing);
        expect(find.text('1:00'), findsNothing);

        // Angehalten ersetzt ein Tipp die Pause.
        await controller.stop();
        await tester.pump();
        await tester.tap(normalKey());
        await tester.pump();
        expect(controller.phase, RestTimerPhase.running);
        expect(controller.remainingSeconds, 180);
      });
    });

    testWidgets('folgen der Vorgabe, auch bei gleicher Dauer', (tester) {
      return runRestTimerTest((fixture) async {
        await pumpSheet(tester, fixture);

        fixture.restSettings.emit(
          const TrainingRestSettings(
            warmupRestSeconds: 150,
            normalRestSeconds: 150,
          ),
        );
        // Erst kommt die Änderung an, dann baut das Sheet neu.
        await tester.pump();
        await tester.pump();

        expect(find.text('Aufwärmen · 2:30'), findsOneWidget);
        expect(find.text('Normal · 2:30'), findsOneWidget);
      });
    });

    testWidgets('VoiceOver nennt Art und Dauer, Tasten mindestens 44 pt', (
      tester,
    ) {
      return runRestTimerTest((fixture) async {
        final semantics = tester.ensureSemantics();
        await pumpSheet(tester, fixture);

        expect(
          find.bySemanticsLabel('Aufwärmpause 2 Minuten starten'),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel('Normale Pause 3 Minuten starten'),
          findsOneWidget,
        );
        for (final key in [warmupKey(), normalKey()]) {
          expect(tester.getSize(key).height, greaterThanOrEqualTo(44));
        }
        // Nebeneinander bei normaler Schrift.
        expect(
          tester.getTopLeft(warmupKey()).dy,
          tester.getTopLeft(normalKey()).dy,
        );
        semantics.dispose();
      });
    });

    testWidgets(
      'stehen knapp unter der Stapel-Schwelle mit 30:00 nebeneinander '
      'ohne Überlauf',
      (tester) {
        return runRestTimerTest((fixture) async {
          fixture.restSettings.emit(
            const TrainingRestSettings(
              warmupRestSeconds: 1800,
              normalRestSeconds: 1800,
            ),
          );
          await pumpSheet(tester, fixture, textScale: 1.25, width: 320);

          await tester.ensureVisible(normalKey());
          await tester.pumpAndSettle();
          expect(find.textContaining('30:00'), findsWidgets);
          expect(
            tester.getTopLeft(warmupKey()).dy,
            tester.getTopLeft(normalKey()).dy,
          );
          expect(tester.getRect(normalKey()).right, lessThanOrEqualTo(320));
          expect(tester.takeException(), isNull);
        });
      },
    );

    for (final scale in [1.3, 2.0]) {
      testWidgets('stehen bei Textgröße $scale untereinander ohne Überlauf', (
        tester,
      ) {
        return runRestTimerTest((fixture) async {
          final controller = await pumpSheet(
            tester,
            fixture,
            textScale: scale,
            width: 320,
          );

          await tester.ensureVisible(normalKey());
          await tester.pumpAndSettle();
          final warmup = tester.getRect(warmupKey());
          final normal = tester.getRect(normalKey());
          expect(normal.top, greaterThanOrEqualTo(warmup.bottom));
          expect(warmup.height, greaterThanOrEqualTo(44));
          expect(normal.height, greaterThanOrEqualTo(44));
          expect(normal.right, lessThanOrEqualTo(320));
          expect(tester.takeException(), isNull);

          await tester.tap(normalKey());
          await tester.pump();
          expect(controller.remainingSeconds, 180);
        });
      });
    }
  });
}
