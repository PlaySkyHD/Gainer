import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/timer/rest_timer_state.dart';
import 'package:gainer_mobile/domain/models/timer/training_rest_settings.dart';

import 'rest_timer_test_support.dart';

void main() {
  group('Pausentimer nur manuell starten', () {
    testWidgets('Satz erfasst ohne Timeraktion startet keinen Timer', (tester) {
      return runRestTimerTest((fixture) async {
        final controller = fixture.controllerFor();
        await controller.load();

        await controller.onSetRecorded();
        await advanceRestTimer(tester, fixture.clock, 60);

        expect(controller.phase, RestTimerPhase.ready);
        expect(fixture.notifications.scheduled, isEmpty);
      });
    });

    testWidgets('Timeransicht öffnen zeigt 3:00 bereit ohne Lauf', (tester) {
      return runRestTimerTest((fixture) async {
        final controller = fixture.controllerFor();
        await controller.load();

        expect(controller.phase, RestTimerPhase.ready);
        expect(controller.remainingSeconds, 180);
        await advanceRestTimer(tester, fixture.clock, 5);
        expect(controller.phase, RestTimerPhase.ready);
        expect(controller.remainingSeconds, 180);
      });
    });
  });

  group('Dauer wählen und Shortcuts', () {
    testWidgets('Shortcut 2:30 startet einen Timer mit 2:30', (tester) {
      return runRestTimerTest((fixture) async {
        final controller = fixture.controllerFor();
        await controller.load();
        await controller.addShortcut(150);
        await controller.startShortcut(150);

        expect(controller.phase, RestTimerPhase.running);
        expect(controller.remainingSeconds, 150);
        expect(
          fixture.notifications.scheduled.single.targetAtUtc,
          restTimerStart.add(const Duration(seconds: 150)),
        );
      });
    });

    testWidgets('+15 s bei 0:40 ergibt 0:55 und plant neu', (tester) {
      return runRestTimerTest((fixture) async {
        final controller = fixture.controllerFor();
        await controller.load();
        await controller.start();
        await advanceRestTimer(tester, fixture.clock, 140);
        expect(controller.remainingSeconds, 40);

        await controller.adjust(15);

        expect(controller.remainingSeconds, 55);
        expect(fixture.notifications.scheduled, hasLength(2));
        expect(
          fixture.notifications.scheduled.last.targetAtUtc,
          fixture.clock.now.add(const Duration(seconds: 55)),
        );
        expect(
          fixture.notifications.scheduled.last.generation,
          greaterThan(fixture.notifications.scheduled.first.generation),
        );
      });
    });

    testWidgets('Shortcuts lassen sich anlegen, löschen und bleiben erhalten', (
      tester,
    ) {
      return runRestTimerTest((fixture) async {
        final controller = fixture.controllerFor();
        await controller.load();

        await controller.addShortcut(150);
        expect(controller.shortcuts.seconds, [60, 120, 180, 150]);
        await controller.removeShortcut(60);
        expect(controller.shortcuts.seconds, [120, 180, 150]);
        await controller.moveShortcut(2, 0);
        expect(controller.shortcuts.seconds, [150, 120, 180]);

        final reloaded = fixture.controllerFor();
        await reloaded.load();
        expect(reloaded.shortcuts.seconds, [150, 120, 180]);
      });
    });

    testWidgets('Shortcut wird während des Laufs nicht gewechselt', (tester) {
      return runRestTimerTest((fixture) async {
        final controller = fixture.controllerFor();
        await controller.load();
        await controller.start();

        await controller.startShortcut(60);

        expect(controller.phase, RestTimerPhase.running);
        expect(controller.remainingSeconds, 180);
      });
    });
  });

  group('Stop pausiert, Start setzt fort', () {
    testWidgets('Stop bei 1:10 und Start nach 30 s läuft mit 1:10 weiter', (
      tester,
    ) {
      return runRestTimerTest((fixture) async {
        final controller = fixture.controllerFor();
        await controller.load();
        await controller.startShortcut(70);
        expect(controller.remainingSeconds, 70);

        final cancelsBeforeStop = fixture.notifications.cancelCount;
        await controller.stop();
        expect(controller.phase, RestTimerPhase.paused);
        expect(fixture.notifications.cancelCount, cancelsBeforeStop + 1);
        await advanceRestTimer(tester, fixture.clock, 30);
        expect(controller.remainingSeconds, 70);

        await controller.start();

        expect(controller.phase, RestTimerPhase.running);
        expect(controller.remainingSeconds, 70);
        expect(
          fixture.notifications.scheduled.last.targetAtUtc,
          fixture.clock.now.add(const Duration(seconds: 70)),
        );
      });
    });
  });

  group('Schließen setzt zurück', () {
    testWidgets(
      'X nach laufendem Timer zeigt 3:00 bereit und entfernt die Benachrichtigung',
      (tester) {
        return runRestTimerTest((fixture) async {
          final controller = fixture.controllerFor();
          await controller.load();
          await controller.start();
          await advanceRestTimer(tester, fixture.clock, 120);
          final cancelsBefore = fixture.notifications.cancelCount;

          await controller.close();

          expect(controller.phase, RestTimerPhase.ready);
          expect(controller.remainingSeconds, 180);
          expect(fixture.notifications.cancelCount, cancelsBefore + 1);

          await advanceRestTimer(tester, fixture.clock, 600);
          final reopened = fixture.controllerFor();
          await reopened.load();
          expect(reopened.phase, RestTimerPhase.ready);
          expect(reopened.remainingSeconds, 180);
        });
      },
    );
  });

  group('Ablauf signalisieren', () {
    testWidgets(
      'Ablauf im Vordergrund mit Berechtigung: gewählter Ton und Haptik genau einmal',
      (tester) {
        return runRestTimerTest((fixture) async {
          final controller = fixture.controllerFor();
          await controller.load();
          await controller.selectSound('boxing_bell');
          fixture.alerts.played.clear();
          fixture.alerts.plays = 0;
          await controller.start();

          await advanceRestTimer(tester, fixture.clock, 180);

          expect(controller.phase, RestTimerPhase.expired);
          expect(controller.remainingSeconds, 0);
          expect(fixture.alerts.played, ['boxing_bell']);
          expect(fixture.haptics.intents, [HapticIntent.timerComplete]);

          await advanceRestTimer(tester, fixture.clock, 30);
          expect(controller.phase, RestTimerPhase.expired);
          expect(controller.remainingSeconds, 0);
          expect(fixture.alerts.plays, 1);
          expect(fixture.haptics.intents, hasLength(1));
        });
      },
    );

    testWidgets(
      'Ablauf im Vordergrund nach Rückkehr aus dem Hintergrund: App-Ton',
      (tester) {
        return runRestTimerTest((fixture) async {
          final controller = fixture.controllerFor();
          await controller.load();
          await controller.startShortcut(60);

          controller.didChangeAppLifecycleState(AppLifecycleState.paused);
          controller.didChangeAppLifecycleState(AppLifecycleState.resumed);
          await tester.pump();
          await advanceRestTimer(tester, fixture.clock, 60);

          expect(controller.phase, RestTimerPhase.expired);
          expect(fixture.alerts.played, ['digital_alarm']);
          expect(fixture.haptics.intents, [HapticIntent.timerComplete]);
        });
      },
    );

    testWidgets(
      'Ablauf im Vordergrund ohne Berechtigung: Ton und Haptik genau einmal',
      (tester) {
        return runRestTimerTest((fixture) async {
          fixture.notifications.permission = false;
          final controller = fixture.controllerFor();
          await controller.load();
          await controller.startShortcut(60);

          await advanceRestTimer(tester, fixture.clock, 60);
          expect(controller.phase, RestTimerPhase.expired);
          expect(fixture.alerts.played, ['digital_alarm']);
          expect(fixture.haptics.intents, [HapticIntent.timerComplete]);

          await advanceRestTimer(tester, fixture.clock, 30);
          expect(fixture.alerts.plays, 1);
          expect(fixture.haptics.intents, hasLength(1));
        });
      },
    );

    testWidgets(
      'Ablauf im Vordergrund: scheitert der gewählte Ton, ertönt der Systemton',
      (tester) {
        return runRestTimerTest((fixture) async {
          fixture.alerts.failing.add('digital_alarm');
          final controller = fixture.controllerFor();
          await controller.load();
          await controller.startShortcut(60);

          await advanceRestTimer(tester, fixture.clock, 60);

          expect(controller.phase, RestTimerPhase.expired);
          expect(fixture.alerts.played, ['digital_alarm', 'system']);
          expect(fixture.haptics.intents, [HapticIntent.timerComplete]);
        });
      },
    );

    testWidgets(
      'Ablauf bei inaktiver, aber geöffneter App (Kontrollzentrum): App-Ton',
      (tester) {
        return runRestTimerTest((fixture) async {
          final controller = fixture.controllerFor();
          await controller.load();
          await controller.startShortcut(60);

          controller.didChangeAppLifecycleState(AppLifecycleState.inactive);
          await advanceRestTimer(tester, fixture.clock, 60);

          expect(controller.phase, RestTimerPhase.expired);
          expect(fixture.alerts.played, ['digital_alarm']);
          expect(fixture.haptics.intents, [HapticIntent.timerComplete]);
        });
      },
    );

    testWidgets(
      'Ersatzton entfällt, wenn die App vor dem Fehler in den Hintergrund geht',
      (tester) {
        return runRestTimerTest((fixture) async {
          final failure = Completer<void>();
          fixture.alerts.pending['digital_alarm'] = failure;
          final controller = fixture.controllerFor();
          await controller.load();
          await controller.startShortcut(60);

          await advanceRestTimer(tester, fixture.clock, 60);
          controller.didChangeAppLifecycleState(AppLifecycleState.paused);
          failure.completeError(StateError('timer_sound_failed'));
          await tester.pump();

          expect(fixture.alerts.played, ['digital_alarm']);
        });
      },
    );

    testWidgets(
      'Im Hintergrund abgelaufen: nach der Rückkehr kein verspäteter App-Ton',
      (tester) {
        return runRestTimerTest((fixture) async {
          final controller = fixture.controllerFor();
          await controller.load();
          await controller.startShortcut(60);

          // iOS hält die App im Hintergrund an: kein Tick bis zur Rückkehr.
          controller.didChangeAppLifecycleState(AppLifecycleState.paused);
          // Rückkehr kurz nach dem Ende: die Mitteilung hat schon getönt.
          fixture.clock.now = fixture.clock.now.add(
            const Duration(seconds: 62),
          );
          // Der Speicher antwortet erst nach dem nächsten Tick.
          final gate = fixture.store.loadGate = Completer<void>();
          controller.didChangeAppLifecycleState(AppLifecycleState.resumed);
          await tester.pump(const Duration(seconds: 1));
          gate.complete();
          await tester.pump();

          expect(controller.phase, RestTimerPhase.expired);
          expect(fixture.alerts.plays, 0);
          expect(fixture.haptics.intents, isEmpty);
        });
      },
    );

    testWidgets('Verspäteter Tick bei geöffneter App: Ton und Haptik bleiben', (
      tester,
    ) {
      return runRestTimerTest((fixture) async {
        final controller = fixture.controllerFor();
        await controller.load();
        await controller.startShortcut(60);

        // Der Ticker ruckelt: der erste Tick nach dem Ende kommt 4 s später.
        fixture.clock.now = fixture.clock.now.add(const Duration(seconds: 64));
        await tester.pump(const Duration(seconds: 1));

        expect(controller.phase, RestTimerPhase.expired);
        expect(fixture.alerts.played, ['digital_alarm']);
        expect(fixture.haptics.intents, [HapticIntent.timerComplete]);
      });
    });

    testWidgets(
      'Ende bei inaktiver App, Rückkehr vor dem nächsten Tick: App-Ton',
      (tester) {
        return runRestTimerTest((fixture) async {
          final controller = fixture.controllerFor();
          await controller.load();
          await controller.startShortcut(60);

          controller.didChangeAppLifecycleState(AppLifecycleState.inactive);
          fixture.clock.now = fixture.clock.now.add(
            const Duration(seconds: 60),
          );
          controller.didChangeAppLifecycleState(AppLifecycleState.resumed);
          await tester.pump();

          expect(controller.phase, RestTimerPhase.expired);
          expect(fixture.alerts.played, ['digital_alarm']);
          expect(fixture.haptics.intents, [HapticIntent.timerComplete]);
        });
      },
    );

    testWidgets(
      'Ende bei geöffneter App, Verlassen vor dem nächsten Tick: App-Ton',
      (tester) {
        return runRestTimerTest((fixture) async {
          final controller = fixture.controllerFor();
          await controller.load();
          await controller.startShortcut(60);

          fixture.clock.now = fixture.clock.now.add(
            const Duration(seconds: 60),
          );
          controller.didChangeAppLifecycleState(AppLifecycleState.inactive);
          controller.didChangeAppLifecycleState(AppLifecycleState.hidden);
          await tester.pump();

          expect(controller.phase, RestTimerPhase.expired);
          expect(fixture.alerts.played, ['digital_alarm']);
          expect(fixture.haptics.intents, [HapticIntent.timerComplete]);
        });
      },
    );

    testWidgets('Ablauf löscht die geplante Benachrichtigung nicht', (tester) {
      return runRestTimerTest((fixture) async {
        final controller = fixture.controllerFor();
        await controller.load();
        await controller.startShortcut(60);
        final cancelsBefore = fixture.notifications.cancelCount;

        await advanceRestTimer(tester, fixture.clock, 60);

        expect(controller.phase, RestTimerPhase.expired);
        expect(fixture.notifications.cancelCount, cancelsBefore);
        expect(fixture.notifications.scheduled, hasLength(1));
      });
    });

    testWidgets('Abgelaufener Timer startet nicht ohne Nutzeraktion neu', (
      tester,
    ) {
      return runRestTimerTest((fixture) async {
        final controller = fixture.controllerFor();
        await controller.load();
        await controller.start();
        await advanceRestTimer(tester, fixture.clock, 200);

        expect(controller.phase, RestTimerPhase.expired);
        expect(fixture.notifications.scheduled, hasLength(1));
      });
    });

    testWidgets(
      'Rückkehr zur Trainingszeit erst nach vollständigem Satz (onSetRecorded)',
      (tester) {
        return runRestTimerTest((fixture) async {
          final controller = fixture.controllerFor();
          await controller.load();
          await controller.startShortcut(60);
          await advanceRestTimer(tester, fixture.clock, 60);
          expect(controller.phase, RestTimerPhase.expired);

          // Gewicht eingetragen, Wiederholungen noch offen: kein Satz erfasst.
          await advanceRestTimer(tester, fixture.clock, 20);
          expect(controller.phase, RestTimerPhase.expired);
          expect(controller.remainingSeconds, 0);

          // Quittiert steht die Vorgabe der nächsten Art bereit, nicht die
          // zuletzt gestartete Shortcut-Dauer.
          await controller.onSetRecorded();
          expect(controller.phase, RestTimerPhase.ready);
          expect(controller.remainingSeconds, 180);
        });
      },
    );

    testWidgets(
      'Verweigerte Benachrichtigungen blockieren das Training nicht',
      (tester) {
        return runRestTimerTest((fixture) async {
          fixture.notifications.permission = false;
          final controller = fixture.controllerFor();
          await controller.load();

          await controller.start();
          await advanceRestTimer(tester, fixture.clock, 30);

          expect(controller.phase, RestTimerPhase.running);
          expect(controller.remainingSeconds, 150);
          expect(controller.notificationsUnavailable, isTrue);
          expect(fixture.notifications.scheduled, isEmpty);
        });
      },
    );

    testWidgets(
      'Ablauf im Hintergrund erzeugt keinen Ton, Anzeige bleibt 0:00',
      (tester) {
        return runRestTimerTest((fixture) async {
          final controller = fixture.controllerFor();
          await controller.load();
          await controller.startShortcut(60);

          expect(fixture.notifications.scheduled, hasLength(1));

          controller.didChangeAppLifecycleState(AppLifecycleState.paused);
          await advanceRestTimer(tester, fixture.clock, 120);
          controller.didChangeAppLifecycleState(AppLifecycleState.resumed);
          await tester.pump();

          expect(controller.phase, RestTimerPhase.expired);
          expect(controller.remainingSeconds, 0);
          expect(fixture.alerts.plays, 0);
          expect(fixture.haptics.intents, isEmpty);
        });
      },
    );
  });

  group('Eine Timerwahrheit', () {
    testWidgets('Rückkehr aus dem Hintergrund nach 30 s zeigt 2:30', (tester) {
      return runRestTimerTest((fixture) async {
        final controller = fixture.controllerFor();
        await controller.load();
        await controller.start();

        controller.didChangeAppLifecycleState(AppLifecycleState.paused);
        await advanceRestTimer(tester, fixture.clock, 30);
        controller.didChangeAppLifecycleState(AppLifecycleState.resumed);
        await tester.pump();

        expect(controller.phase, RestTimerPhase.running);
        expect(controller.remainingSeconds, 150);
        expect(fixture.notifications.scheduled, hasLength(1));
      });
    });

    testWidgets(
      'Prozessende während der Pause stellt den Timer ohne doppelte Benachrichtigung her',
      (tester) {
        return runRestTimerTest((fixture) async {
          final first = fixture.controllerFor();
          await first.load();
          await first.start();
          await advanceRestTimer(tester, fixture.clock, 30);

          // Neustart: der neue Controller liest nur den Speicher und plant nicht erneut.
          final restarted = fixture.controllerFor();
          await restarted.load();

          expect(restarted.phase, RestTimerPhase.running);
          expect(restarted.remainingSeconds, 150);
          expect(fixture.notifications.scheduled, hasLength(1));
        });
      },
    );

    testWidgets('Prozessende nach Ablauf stellt den Timer als abgelaufen her', (
      tester,
    ) {
      return runRestTimerTest((fixture) async {
        final first = fixture.controllerFor();
        await first.load();
        await first.start();
        await advanceRestTimer(tester, fixture.clock, 200);
        expect(fixture.haptics.intents, [HapticIntent.timerComplete]);
        expect(fixture.alerts.plays, 1);

        final restarted = fixture.controllerFor();
        await restarted.load();

        expect(restarted.phase, RestTimerPhase.expired);
        expect(restarted.remainingSeconds, 0);
        // Ton und Haptik gehören zum Vordergrund und werden nach dem Neustart nicht wiederholt.
        expect(fixture.alerts.plays, 1);
        expect(fixture.haptics.intents, hasLength(1));
      });
    });
  });

  group('Trainingsende', () {
    testWidgets(
      'endForWorkout räumt Zustand und Benachrichtigung ab und nimmt danach keine Aktionen an',
      (tester) {
        return runRestTimerTest((fixture) async {
          final controller = fixture.controllerFor();
          await controller.load();
          await controller.start();
          final cancelsBefore = fixture.notifications.cancelCount;

          await controller.endForWorkout();
          await controller.start();

          expect(controller.phase, RestTimerPhase.ready);
          expect(fixture.notifications.cancelCount, cancelsBefore + 1);
          expect(fixture.notifications.scheduled, hasLength(1));
          expect(
            fixture.store.timerFor(restTimerWorkoutId)!.phase,
            RestTimerPhase.ready,
          );
        });
      },
    );
  });

  group('Pausenvorgaben und Schnellstarts', () {
    testWidgets('Schnellstarts starten mit 2:00 und 3:00', (tester) {
      return runRestTimerTest((fixture) async {
        final controller = fixture.controllerFor();
        await controller.load();

        await controller.startRest(RestKind.warmup);
        expect(controller.phase, RestTimerPhase.running);
        expect(controller.remainingSeconds, 120);
        expect(controller.nextKind, RestKind.warmup);
        expect(
          fixture.notifications.scheduled.single.targetAtUtc,
          restTimerStart.add(const Duration(seconds: 120)),
        );

        // Laufend bleibt die Pause unverändert.
        await controller.startRest(RestKind.normal);
        expect(controller.remainingSeconds, 120);

        // Angehalten ersetzt der Schnellstart die Pause.
        await controller.stop();
        await controller.startRest(RestKind.normal);
        expect(controller.phase, RestTimerPhase.running);
        expect(controller.remainingSeconds, 180);
        expect(controller.nextKind, RestKind.normal);
        expect(fixture.restSettings.saves, isEmpty);
      });
    });

    testWidgets('±15 s gilt nur für diese Pause', (tester) {
      return runRestTimerTest((fixture) async {
        final controller = fixture.controllerFor();
        await controller.load();
        await controller.startRest(RestKind.normal);
        await controller.adjust(15);
        expect(controller.remainingSeconds, 195);

        await advanceRestTimer(tester, fixture.clock, 195);
        expect(controller.phase, RestTimerPhase.expired);
        await controller.onSetRecorded();
        expect(controller.phase, RestTimerPhase.ready);
        expect(controller.remainingSeconds, 180);

        // Auch im Bereit-Zustand: Schließen verwirft die Anpassung.
        await controller.adjust(15);
        expect(controller.remainingSeconds, 195);
        await controller.close();
        expect(controller.remainingSeconds, 180);
      });
    });

    testWidgets('Schließen setzt auf die Vorgabe der Pausenart zurück', (
      tester,
    ) {
      return runRestTimerTest((fixture) async {
        final controller = fixture.controllerFor();
        await controller.load();
        await controller.startRest(RestKind.warmup);
        await advanceRestTimer(tester, fixture.clock, 60);
        await controller.close();
        expect(controller.phase, RestTimerPhase.ready);
        expect(controller.remainingSeconds, 120);

        await controller.startShortcut(60);
        await controller.close();
        expect(controller.remainingSeconds, 120);
      });
    });

    testWidgets('gespeicherte Vorgaben gelten nach dem Laden', (tester) {
      return runRestTimerTest((fixture) async {
        fixture.restSettings.emit(
          const TrainingRestSettings(
            warmupRestSeconds: 90,
            normalRestSeconds: 240,
          ),
        );
        final controller = fixture.controllerFor();
        await controller.load();
        expect(controller.remainingSeconds, 240);
        await controller.startRest(RestKind.warmup);
        expect(controller.remainingSeconds, 90);
      });
    });

    testWidgets('ohne Quelle gelten die Standardwerte', (tester) {
      return runRestTimerTest((fixture) async {
        final controller = fixture.controllerFor(withRestSettings: false);
        await controller.load();
        expect(controller.restSettings, isNull);
        expect(controller.presetSeconds(RestKind.warmup), 120);
        expect(controller.remainingSeconds, 180);
        await controller.startRest(RestKind.warmup);
        expect(controller.remainingSeconds, 120);
      });
    });

    testWidgets('Sync während laufender Pause ändert Restzeit nicht', (tester) {
      return runRestTimerTest((fixture) async {
        final controller = fixture.controllerFor();
        await controller.load();
        await controller.startRest(RestKind.normal);
        await advanceRestTimer(tester, fixture.clock, 110);
        final cancels = fixture.notifications.cancelCount;
        final target = controller.state.targetAtUtc;

        fixture.restSettings.emit(
          const TrainingRestSettings(normalRestSeconds: 240),
        );
        await tester.pump();

        expect(controller.phase, RestTimerPhase.running);
        expect(controller.remainingSeconds, 70);
        expect(controller.state.targetAtUtc, target);
        expect(fixture.notifications.scheduled, hasLength(1));
        expect(fixture.notifications.cancelCount, cancels);

        await advanceRestTimer(tester, fixture.clock, 70);
        await controller.onSetRecorded();
        expect(controller.phase, RestTimerPhase.ready);
        expect(controller.remainingSeconds, 240);
        expect(fixture.restSettings.saves, isEmpty);
      });
    });

    testWidgets('Sync während angehaltener Pause ändert Restzeit nicht', (
      tester,
    ) {
      return runRestTimerTest((fixture) async {
        final controller = fixture.controllerFor();
        await controller.load();
        await controller.startRest(RestKind.normal);
        await advanceRestTimer(tester, fixture.clock, 30);
        await controller.stop();

        fixture.restSettings.emit(
          const TrainingRestSettings(normalRestSeconds: 240),
        );
        await tester.pump();

        expect(controller.phase, RestTimerPhase.paused);
        expect(controller.remainingSeconds, 150);
        await controller.close();
        expect(controller.remainingSeconds, 240);
      });
    });

    testWidgets('Sync im Bereit-Zustand ersetzt die Bereit-Dauer', (tester) {
      return runRestTimerTest((fixture) async {
        final controller = fixture.controllerFor();
        await controller.load();

        fixture.restSettings.emit(
          const TrainingRestSettings(normalRestSeconds: 240),
        );
        await tester.pump();

        expect(controller.phase, RestTimerPhase.ready);
        expect(controller.remainingSeconds, 240);
        expect(fixture.notifications.scheduled, isEmpty);
        // Eine geänderte andere Art lässt die Bereit-Dauer stehen.
        await controller.adjust(15);
        fixture.restSettings.emit(
          const TrainingRestSettings(
            warmupRestSeconds: 60,
            normalRestSeconds: 240,
          ),
        );
        await tester.pump();
        expect(controller.remainingSeconds, 255);
      });
    });

    testWidgets('Satz gleicher Art behält ±15 s für die nächste Pause', (
      tester,
    ) {
      return runRestTimerTest((fixture) async {
        final controller = fixture.controllerFor();
        await controller.load();

        await controller.adjust(15);
        expect(controller.remainingSeconds, 195);
        await controller.selectNextKind(RestKind.normal);
        expect(controller.remainingSeconds, 195);
        await controller.start();
        await controller.close();
        expect(controller.remainingSeconds, 180);
      });
    });

    testWidgets('Satzart wählt im Bereit-Zustand die Vorgabe', (tester) {
      return runRestTimerTest((fixture) async {
        final controller = fixture.controllerFor();
        await controller.load();

        await controller.selectNextKind(RestKind.warmup);
        expect(controller.phase, RestTimerPhase.ready);
        expect(controller.remainingSeconds, 120);
        await controller.selectNextKind(RestKind.normal);
        expect(controller.remainingSeconds, 180);
        expect(fixture.notifications.scheduled, isEmpty);
      });
    });

    testWidgets('Satzart lässt laufende und angehaltene Pausen stehen', (
      tester,
    ) {
      return runRestTimerTest((fixture) async {
        final controller = fixture.controllerFor();
        await controller.load();
        await controller.startRest(RestKind.normal);
        await advanceRestTimer(tester, fixture.clock, 40);
        final cancels = fixture.notifications.cancelCount;

        await controller.selectNextKind(RestKind.warmup);
        expect(controller.phase, RestTimerPhase.running);
        expect(controller.remainingSeconds, 140);
        expect(fixture.notifications.scheduled, hasLength(1));
        expect(fixture.notifications.cancelCount, cancels);

        await controller.stop();
        await controller.selectNextKind(RestKind.normal);
        expect(controller.phase, RestTimerPhase.paused);
        expect(controller.remainingSeconds, 140);
        await controller.selectNextKind(RestKind.warmup);
        await controller.close();
        expect(controller.remainingSeconds, 120);
      });
    });

    testWidgets('Satzart nach Ablauf gilt erst nach dem Quittieren', (tester) {
      return runRestTimerTest((fixture) async {
        final controller = fixture.controllerFor();
        await controller.load();
        await controller.startRest(RestKind.normal);
        await advanceRestTimer(tester, fixture.clock, 180);
        expect(controller.phase, RestTimerPhase.expired);

        await controller.selectNextKind(RestKind.warmup);
        expect(controller.phase, RestTimerPhase.expired);
        expect(controller.remainingSeconds, 0);

        await controller.onSetRecorded();
        expect(controller.phase, RestTimerPhase.ready);
        expect(controller.remainingSeconds, 120);
      });
    });

    testWidgets('Pausenart übersteht einen Neustart', (tester) {
      return runRestTimerTest((fixture) async {
        final controller = fixture.controllerFor();
        await controller.load();
        await controller.selectNextKind(RestKind.warmup);

        final reopened = fixture.controllerFor();
        await reopened.load();
        expect(reopened.nextKind, RestKind.warmup);
        expect(reopened.remainingSeconds, 120);
      });
    });
  });
}
