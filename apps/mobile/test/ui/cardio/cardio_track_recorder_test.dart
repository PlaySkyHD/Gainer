import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/features/cardio/cardio_track_recorder.dart';

void main() {
  final now = DateTime.utc(2026, 10, 18, 10, 5);

  GpsLocationFix fix({
    int ageSeconds = 0,
    double? accuracy = 5,
    double? speed,
  }) => GpsLocationFix(
    atUtc: now.subtract(Duration(seconds: ageSeconds)),
    horizontalAccuracyMeters: accuracy,
    speedMetersPerSecond: speed,
  );

  group('GpsSignal', () {
    test('Grenzen wie im Design', () {
      expect(GpsSignal.of(null, now), GpsSignal.searching);
      expect(GpsSignal.of(fix(accuracy: 10), now), GpsSignal.good);
      expect(GpsSignal.of(fix(accuracy: 10.5), now), GpsSignal.weak);
      expect(GpsSignal.of(fix(accuracy: 25), now), GpsSignal.weak);
      expect(GpsSignal.of(fix(accuracy: 25.5), now), GpsSignal.searching);
      expect(GpsSignal.of(fix(accuracy: null), now), GpsSignal.searching);
      expect(GpsSignal.of(fix(ageSeconds: 10), now), GpsSignal.good);
      expect(GpsSignal.of(fix(ageSeconds: 11), now), GpsSignal.searching);
    });

    test('Beschriftungen', () {
      expect(GpsSignal.searching.label, 'GPS sucht …');
      expect(GpsSignal.weak.label, 'GPS schwach');
      expect(GpsSignal.good.label, 'GPS gut');
    });
  });

  group('CardioAutoPause', () {
    CardioAutoPauseAction step(
      CardioAutoPause autoPause,
      int second, {
      required double speed,
      bool paused = false,
      bool autoPaused = false,
      bool enabled = true,
    }) {
      final at = now.add(Duration(seconds: second));
      return autoPause.next(
        fix: GpsLocationFix(
          atUtc: at,
          horizontalAccuracyMeters: 5,
          speedMetersPerSecond: speed,
        ),
        nowUtc: at,
        state: (paused: paused, autoPaused: autoPaused),
        enabled: enabled,
      );
    }

    test('zu Fuß: 8 s unter 0,6 m/s pausieren, 3 s darüber fortsetzen', () {
      final autoPause = CardioAutoPause(isCycling: false);
      for (var second = 0; second < 8; second++) {
        expect(step(autoPause, second, speed: 0.5), CardioAutoPauseAction.none);
      }
      expect(step(autoPause, 8, speed: 0.5), CardioAutoPauseAction.pause);

      for (var second = 9; second < 12; second++) {
        expect(
          step(autoPause, second, speed: 0.7, paused: true, autoPaused: true),
          CardioAutoPauseAction.none,
        );
      }
      expect(
        step(autoPause, 12, speed: 0.7, paused: true, autoPaused: true),
        CardioAutoPauseAction.resume,
      );
    });

    test('Rad: Grenze 1,5 m/s', () {
      final autoPause = CardioAutoPause(isCycling: true);
      for (var second = 0; second <= 8; second++) {
        expect(step(autoPause, second, speed: 1.6), CardioAutoPauseAction.none);
      }
      for (var second = 10; second < 18; second++) {
        step(autoPause, second, speed: 1.4);
      }
      expect(step(autoPause, 18, speed: 1.4), CardioAutoPauseAction.pause);
    });

    test('ein schneller Ort dazwischen beginnt die Messung neu', () {
      final autoPause = CardioAutoPause(isCycling: false);
      for (var second = 0; second < 6; second++) {
        step(autoPause, second, speed: 0);
      }
      step(autoPause, 6, speed: 2);
      for (var second = 7; second < 15; second++) {
        expect(step(autoPause, second, speed: 0), CardioAutoPauseAction.none);
      }
      expect(step(autoPause, 15, speed: 0), CardioAutoPauseAction.pause);
    });

    test('Pause von Hand und ausgeschaltete Einstellung tun nichts', () {
      final autoPause = CardioAutoPause(isCycling: false);
      for (var second = 0; second < 20; second++) {
        expect(
          step(autoPause, second, speed: 3, paused: true),
          CardioAutoPauseAction.none,
        );
        expect(
          step(autoPause, second, speed: 0, enabled: false),
          CardioAutoPauseAction.none,
        );
      }
    });

    test('veraltete oder ungültige Geschwindigkeit gilt als 0', () {
      expect(CardioAutoPause.effectiveSpeed(null, now), 0);
      expect(CardioAutoPause.effectiveSpeed(fix(speed: 2), now), 2);
      expect(
        CardioAutoPause.effectiveSpeed(fix(speed: 2, ageSeconds: 3), now),
        2,
      );
      expect(
        CardioAutoPause.effectiveSpeed(fix(speed: 2, ageSeconds: 4), now),
        0,
      );
      expect(CardioAutoPause.effectiveSpeed(fix(speed: -1), now), 0);
      expect(CardioAutoPause.effectiveSpeed(fix(), now), 0);
    });
  });

  group('Kilometeransage', () {
    test('zu Fuß mit und ohne Puls', () {
      expect(
        CardioKilometerAnnouncement.text(
          kilometer: 3,
          seconds: 312,
          isCycling: false,
          heartRateBpm: 152,
        ),
        'Kilometer 3, 5:12 pro Kilometer, Puls 152.',
      );
      expect(
        CardioKilometerAnnouncement.text(
          kilometer: 3,
          seconds: 312,
          isCycling: false,
        ),
        'Kilometer 3, 5:12 pro Kilometer.',
      );
    });

    test('Rad mit gerundeter Geschwindigkeit, ohne Puls', () {
      expect(
        CardioKilometerAnnouncement.text(
          kilometer: 10,
          seconds: 129,
          isCycling: true,
          heartRateBpm: 140,
        ),
        'Kilometer 10, 28 km/h.',
      );
      expect(
        CardioKilometerAnnouncement.text(
          kilometer: 1,
          seconds: 0,
          isCycling: true,
        ),
        isNull,
      );
    });
  });
}
