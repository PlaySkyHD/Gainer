import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/native/watch_value_throttle.dart';

/// Test-Timer: merkt Verzögerung und Rückruf, feuert erst auf Anweisung.
class _ManualTimer implements Timer {
  _ManualTimer(this.delay, this.callback);

  final Duration delay;
  final void Function() callback;
  bool _active = true;

  void fire() {
    if (!_active) return;
    _active = false;
    callback();
  }

  @override
  void cancel() => _active = false;

  @override
  bool get isActive => _active;

  @override
  int get tick => 0;
}

/// Drosselung der Uhrwerte (#821).
void main() {
  final t0 = DateTime.utc(2026, 12, 10, 12);
  late DateTime now;
  late List<_ManualTimer> timers;
  late int due;
  late WatchValueThrottle throttle;

  setUp(() {
    now = t0;
    timers = [];
    due = 0;
    throttle = WatchValueThrottle(
      onDue: () => due++,
      clock: () => now,
      timer: (delay, callback) {
        final timer = _ManualTimer(delay, callback);
        timers.add(timer);
        return timer;
      },
    );
  });

  tearDown(() => throttle.dispose());

  WatchValues energy(double? kcal) => (energyKcal: kcal, distanceMeters: null);

  test('rundet Energie auf ganze kcal und Distanz auf ganze Meter', () {
    expect(throttle.values('w1', (energyKcal: 163.6, distanceMeters: 3420.4)), (
      energyKcal: 164.0,
      distanceMeters: 3420.0,
    ));
  });

  test('gibt einen neuen Wert erst 10 s nach dem vorigen frei', () {
    expect(throttle.values('w1', energy(164)), energy(164));

    now = t0.add(const Duration(seconds: 4));
    expect(throttle.values('w1', energy(166)), energy(164));
    expect(timers.single.delay, const Duration(seconds: 6));

    now = t0.add(const Duration(seconds: 10));
    timers.single.fire();
    expect(due, 1);
    expect(throttle.values('w1', energy(166)), energy(166));
  });

  test('ein neuer Wert nach dem Fenster geht sofort', () {
    throttle.values('w1', energy(164));
    now = t0.add(const Duration(seconds: 12));

    expect(throttle.values('w1', energy(170)), energy(170));
    expect(timers, isEmpty);
  });

  test('ein gleich gerundeter Wert wartet auf nichts', () {
    throttle.values('w1', energy(164));
    now = t0.add(const Duration(seconds: 2));

    expect(throttle.values('w1', energy(164.3)), energy(164));
    expect(timers, isEmpty);
  });

  test('mehrere Werte im Fenster planen einen Timer', () {
    throttle.values('w1', energy(164));
    now = t0.add(const Duration(seconds: 3));
    throttle.values('w1', energy(165));
    now = t0.add(const Duration(seconds: 5));
    expect(throttle.values('w1', energy(167)), energy(164));

    expect(timers, hasLength(1));
  });

  test('eine neue Einheit beginnt ohne Wartezeit', () {
    throttle.values('w1', energy(164));
    now = t0.add(const Duration(seconds: 2));
    throttle.values('w1', energy(166));

    expect(throttle.values('c1', energy(12)), energy(12));
    expect(timers.single.isActive, isFalse);
  });

  test('ungültige Werte gehen als fehlend an die Uhr', () {
    expect(
      throttle.values('w1', (energyKcal: double.nan, distanceMeters: null)),
      WatchValueThrottle.none,
    );
  });
}
