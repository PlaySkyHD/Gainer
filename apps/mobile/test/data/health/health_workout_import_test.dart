import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/health/health_workout_import.dart';
import 'package:gainer_mobile/data/services/platform/health_activity_platform.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';

HealthWorkout _workout({
  HealthWorkoutKind kind = HealthWorkoutKind.running,
  bool indoor = false,
  String bundle = 'com.apple.health',
  bool fromThisApp = false,
  String? syncIdentifier,
  int heartRatePoints = 0,
  Duration duration = const Duration(minutes: 30),
  String uuid = 'a',
}) => HealthWorkout(
  uuid: uuid,
  kind: kind,
  isIndoor: indoor,
  startUtc: DateTime.utc(2026, 11, 28, 7),
  endUtc: DateTime.utc(2026, 11, 28, 7).add(duration),
  sourceName: 'Quelle',
  sourceBundleIdentifier: bundle,
  fromThisApp: fromThisApp,
  syncIdentifier: syncIdentifier,
  heartRate: [
    for (var i = 0; i < heartRatePoints; i++)
      HealthHeartRatePoint(offset: Duration(seconds: i), bpm: 120),
  ],
);

HealthHeartRatePoint _hr(int seconds, double bpm) => HealthHeartRatePoint(
  offset: Duration(seconds: seconds),
  bpm: bpm,
);

void main() {
  group('Sportart', () {
    final table = <(HealthWorkoutKind, bool, CardioActivityType?)>[
      (HealthWorkoutKind.running, false, CardioActivityType.running),
      (HealthWorkoutKind.running, true, CardioActivityType.running),
      (HealthWorkoutKind.walking, false, CardioActivityType.walking),
      (HealthWorkoutKind.hiking, false, CardioActivityType.hiking),
      (HealthWorkoutKind.cycling, true, CardioActivityType.indoorCycling),
      // Ohne Indoor-Kennzeichen ist Rad „Rad draußen“ (#823).
      (HealthWorkoutKind.cycling, false, CardioActivityType.outdoorCycling),
      (HealthWorkoutKind.rowing, true, CardioActivityType.rowing),
      (HealthWorkoutKind.elliptical, true, CardioActivityType.elliptical),
      (HealthWorkoutKind.stairClimbing, true, CardioActivityType.stairStepper),
      (
        HealthWorkoutKind.crossCountrySkiing,
        true,
        CardioActivityType.skiErgometer,
      ),
      (HealthWorkoutKind.crossCountrySkiing, false, null),
      (HealthWorkoutKind.other, true, null),
    ];
    for (final (kind, indoor, expected) in table) {
      test('${kind.name}, indoor $indoor → ${expected?.wireName}', () {
        expect(
          HealthWorkoutImport.activityTypeOf(
            _workout(kind: kind, indoor: indoor),
          ),
          expected,
        );
      });
    }

    test('unbekannte Namen aus Swift sind „other“', () {
      expect(HealthWorkoutKind.fromWire('swimming'), HealthWorkoutKind.other);
      expect(HealthWorkoutKind.fromWire('hiking'), HealthWorkoutKind.hiking);
      expect(HealthWorkoutKind.fromWire('rowing'), HealthWorkoutKind.rowing);
    });
  });

  test('erkennt eigene Workouts an App und Sync-Kennung', () {
    expect(
      HealthWorkoutImport.isFromGainer(_workout(fromThisApp: true)),
      isTrue,
    );
    expect(
      HealthWorkoutImport.isFromGainer(
        _workout(syncIdentifier: 'gainer.cardio.v1.x'),
      ),
      isTrue,
    );
    expect(
      HealthWorkoutImport.isFromGainer(
        _workout(syncIdentifier: 'gainer.health.workout.v1.x'),
      ),
      isTrue,
    );
    expect(
      HealthWorkoutImport.isFromGainer(_workout(syncIdentifier: 'garmin-1')),
      isFalse,
    );
  });

  group('Überlappung', () {
    final start = DateTime.utc(2026, 11, 28, 7);
    DateTime at(int minutes) => start.add(Duration(minutes: minutes));

    test('ab der Hälfte der kürzeren Dauer dieselbe Einheit', () {
      expect(
        HealthWorkoutImport.isSameActivity(at(0), at(60), at(50), at(70)),
        isTrue,
      );
      expect(
        HealthWorkoutImport.isSameActivity(at(0), at(60), at(51), at(71)),
        isFalse,
      );
      expect(
        HealthWorkoutImport.isSameActivity(at(0), at(30), at(30), at(60)),
        isFalse,
      );
    });

    test('bevorzugt Quellen außer Strava, dann Puls, dann Dauer', () {
      final strava = _workout(
        bundle: 'com.strava.stravaride',
        heartRatePoints: 500,
        uuid: 's',
      );
      final watch = _workout(heartRatePoints: 10, uuid: 'w');
      final richer = _workout(heartRatePoints: 20, uuid: 'r');
      final longer = _workout(
        heartRatePoints: 20,
        duration: const Duration(minutes: 40),
        uuid: 'l',
      );
      final sorted = [strava, watch, richer, longer]
        ..sort(HealthWorkoutImport.preferenceOrder);
      expect([for (final w in sorted) w.uuid], ['l', 'r', 'w', 's']);
    });
  });

  group('Pulsreihe', () {
    test('Mittelwert je 5-s-Intervall ab Beginn', () {
      final result = HealthWorkoutImport.resampleHeartRate([
        _hr(0, 100),
        _hr(4, 110),
        _hr(5, 120),
        _hr(12, 131),
      ], const Duration(seconds: 15));
      expect(result, [105, 120, 131, 131]);
    });

    test('füllt Lücken bis zwei Intervalle mit dem vorigen Wert, sonst 0', () {
      final result = HealthWorkoutImport.resampleHeartRate([
        _hr(0, 100),
        _hr(15, 110),
        _hr(50, 120),
      ], const Duration(seconds: 50));
      expect(result, [100, 100, 100, 110, 110, 110, 0, 0, 0, 0, 120]);
    });

    test('ungültige Werte werden 0 und füllen nichts', () {
      final result = HealthWorkoutImport.resampleHeartRate([
        _hr(0, 300),
        _hr(5, 20),
        _hr(10, 140),
      ], const Duration(seconds: 15));
      expect(result, [0, 0, 140, 140]);
    });

    test('ohne Pulswerte eine leere Reihe', () {
      expect(
        HealthWorkoutImport.resampleHeartRate(
          const [],
          const Duration(minutes: 30),
        ),
        isEmpty,
      );
      expect(
        HealthWorkoutImport.resampleHeartRate([
          _hr(0, 10),
        ], const Duration(minutes: 1)),
        isEmpty,
      );
    });

    test('nie mehr Werte als App und Server erlauben', () {
      for (final millis in [1, 4999, 5000, 5001, 61700, 86400000]) {
        final duration = Duration(milliseconds: millis);
        final points = [
          for (var s = 0; s <= duration.inSeconds; s += 1) _hr(s, 120),
        ];
        final result = HealthWorkoutImport.resampleHeartRate(points, duration);
        final serverMax =
            (duration.inMicroseconds /
                    Duration.microsecondsPerSecond /
                    HealthWorkoutImport.sampleIntervalSeconds)
                .ceil() +
            1;
        final appMax =
            (duration.inSeconds / HealthWorkoutImport.sampleIntervalSeconds)
                .ceil() +
            1;
        expect(result.length, lessThanOrEqualTo(serverMax), reason: '$millis');
        expect(result.length, lessThanOrEqualTo(appMax), reason: '$millis');
      }
    });
  });

  group('Einheit', () {
    final now = DateTime.utc(2026, 11, 29, 12);

    test('nimmt Grenzen von App und Server ein', () {
      expect(
        HealthWorkoutImport.sessionFrom(
          _workout(duration: const Duration(hours: 24, seconds: 1)),
          CardioActivityType.running,
          now: now,
        ),
        isNull,
      );
      final session = HealthWorkoutImport.sessionFrom(
        _workout(duration: const Duration(hours: 24)),
        CardioActivityType.running,
        now: now,
      );
      expect(session, isNotNull);
      expect(session!.sampleIntervalSeconds, inInclusiveRange(1, 60));
    });

    test('kürzt den Quellnamen auf 100 Zeichen', () {
      final session = HealthWorkoutImport.sessionFrom(
        HealthWorkout(
          uuid: 'B0000000-0000-4000-8000-000000000001',
          kind: HealthWorkoutKind.walking,
          isIndoor: false,
          startUtc: DateTime.utc(2026, 11, 28, 7),
          endUtc: DateTime.utc(2026, 11, 28, 8),
          sourceName: 'x' * 150,
          sourceBundleIdentifier: 'com.example',
        ),
        CardioActivityType.walking,
        now: now,
      );
      expect(session!.sourceName, hasLength(100));
      expect(session.sessionId, 'b0000000-0000-4000-8000-000000000001');
      expect(session.source, CardioSessionSource.healthKit);
      expect(session.heartRateBpm, isEmpty);
    });
  });
}
