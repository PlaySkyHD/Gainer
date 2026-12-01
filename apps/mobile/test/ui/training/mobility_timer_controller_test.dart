import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/features/training/mobility_timer_controller.dart';

// Timer eines Mobilitätseintrags: zwei Phasen bei „je Seite“ mit Haptik beim
// Seitenwechsel, sonst eine Phase (Issue #423).

void main() {
  late DateTime now;
  late int switches;
  late int finishes;

  MobilityTimerController timer({required int seconds, required bool perSide}) {
    final controller = MobilityTimerController(
      durationSeconds: seconds,
      perSide: perSide,
      clock: () => now,
      onSideSwitch: () async => switches++,
      onFinished: () async => finishes++,
    );
    addTearDown(controller.dispose);
    return controller;
  }

  void advance(MobilityTimerController controller, int seconds) {
    now = now.add(Duration(seconds: seconds));
    controller.tick();
  }

  setUp(() {
    now = DateTime.utc(2026, 12, 1, 18);
    switches = 0;
    finishes = 0;
  });

  test('30 s je Seite laufen als zwei Phasen von je 30 s', () {
    final controller = timer(seconds: 30, perSide: true)..start();

    expect(controller.phaseCount, 2);
    expect(controller.currentPhase, 1);
    expect(controller.phaseLabel, 'Seite 1 von 2');
    expect(controller.remainingSeconds, 30);

    advance(controller, 29);
    expect(controller.currentPhase, 1);
    expect(controller.remainingSeconds, 1);
    expect(switches, 0);

    advance(controller, 1);
    expect(controller.currentPhase, 2);
    expect(controller.phaseLabel, 'Seite 2 von 2');
    expect(controller.remainingSeconds, 30);
    expect(controller.isRunning, isTrue);
    expect(switches, 1);
    expect(finishes, 0);

    advance(controller, 30);
    expect(controller.isFinished, isTrue);
    expect(controller.remainingSeconds, 0);
    expect(switches, 1);
    expect(finishes, 1);
  });

  test('ein später Tick verkürzt die zweite Seite nicht', () {
    final controller = timer(seconds: 30, perSide: true)..start();

    advance(controller, 31);

    expect(controller.currentPhase, 2);
    expect(controller.remainingSeconds, 29);
  });

  test('60 s ohne Seiten laufen als genau eine Phase', () {
    final controller = timer(seconds: 60, perSide: false)..start();

    expect(controller.phaseCount, 1);
    expect(controller.phaseLabel, isNull);
    expect(controller.remainingSeconds, 60);

    advance(controller, 60);

    expect(controller.isFinished, isTrue);
    expect(switches, 0);
    expect(finishes, 1);
  });

  test('Anhalten behält die Restzeit, Start nach dem Ende beginnt neu', () {
    final controller = timer(seconds: 30, perSide: true)..start();

    advance(controller, 10);
    controller.pause();
    now = now.add(const Duration(minutes: 5));
    expect(controller.remainingSeconds, 20);
    expect(controller.isRunning, isFalse);

    controller.start();
    advance(controller, 20);
    advance(controller, 30);
    expect(controller.isFinished, isTrue);

    controller.start();
    expect(controller.currentPhase, 1);
    expect(controller.remainingSeconds, 30);
  });
}
