import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_analysis.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_draft.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_zones.dart';

CardioSession session(List<int> bpm, {List<int> rr = const []}) =>
    CardioSession(
      sessionId: '00000000-0000-4000-8000-000000000001',
      startedAtUtc: DateTime.utc(2026, 10, 18, 10),
      endedAtUtc: DateTime.utc(2026, 10, 18, 10, 0, 25),
      targetZone: const CardioTargetZone(lowBpm: 120, highBpm: 140),
      heartRateBpm: bpm,
      rrIntervalsMs: rr,
      createdAtUtc: DateTime.utc(2026, 10, 18, 10, 1),
      updatedAtUtc: DateTime.utc(2026, 10, 18, 10, 1),
    );

final _isValidTarget = predicate<CardioZone>(
  (zone) =>
      CardioTargetZone(lowBpm: zone.lowBpm, highBpm: zone.highBpm).isValid,
  'is a valid target zone',
);

void main() {
  group('Pausen', _pauseTests);
  group('CardioSession', () {
    test('json round trip omits null optionals', () {
      final value = session([100, 0, 130]);
      final json = value.toJson();
      expect(json.containsKey('notes'), isFalse);
      expect(json['activityType'], 'IndoorCycling');
      final back = CardioSession.fromJson(
        Map<String, dynamic>.from(
          (json..['distanceKm'] = 14.2).cast<String, dynamic>(),
        ),
      );
      expect(back.heartRateBpm, [100, 0, 130]);
      expect(back.distanceKm, 14.2);
      expect(
        back.targetZone,
        const CardioTargetZone(lowBpm: 120, highBpm: 140),
      );
      expect(CardioActivityType.indoorCycling.label, 'Rad-Ergometer');
    });

    test(
      'every activity type has its wire name, power, indoor and GPS flag',
      () {
        expect(
          {
            for (final type in CardioActivityType.values)
              type.wireName: (
                type.label,
                type.hasPower,
                type.isIndoor,
                type.supportsGps,
                type.isCycling,
              ),
          },
          {
            'IndoorCycling': ('Rad-Ergometer', true, true, false, false),
            'Running': ('Laufen', false, false, true, false),
            'Walking': ('Gehen', false, false, true, false),
            'Hiking': ('Wandern', false, false, true, false),
            'OutdoorCycling': ('Rad draußen', false, false, true, true),
            'Rowing': ('Rudergerät', true, true, false, false),
            'Elliptical': ('Crosstrainer', false, true, false, false),
            'SkiErgometer': ('Ski-Ergometer', true, true, false, false),
            'StairStepper': ('Stepper', false, true, false, false),
          },
        );
        for (final type in CardioActivityType.values) {
          expect(CardioActivityType.fromWireName(type.wireName), type);
          final json = session([120]).toJson()
            ..['activityType'] = type.wireName;
          expect(
            CardioSession.fromJson(json.cast<String, dynamic>()).activityType,
            type,
          );
        }
        expect(
          () => CardioActivityType.fromWireName('Swimming'),
          throwsFormatException,
        );
        expect(CardioActivityType.tryFromWireName('Swimming'), isNull);
      },
    );
  });

  group('CardioAnalysis', () {
    test('spec example: avg, max and time in zone ignore no-signal values', () {
      final analysis = CardioAnalysis.of(session([118, 125, 0, 141, 130]));
      expect(analysis.averageBpm, 128.5);
      expect(analysis.maxBpm, 141);
      expect(analysis.timeInZone, const Duration(seconds: 10));
      expect(analysis.zoneShare, 0.5);
      expect(analysis.activeDuration, const Duration(seconds: 25));
      expect(analysis.rmssdMs, isNull);
    });

    test('no signal gives no average', () {
      final analysis = CardioAnalysis.of(session([0, 0]));
      expect(analysis.averageBpm, isNull);
      expect(analysis.maxBpm, isNull);
      expect(analysis.zoneShare, isNull);
    });

    List<int> alternating(int pairs) => [
      for (var i = 0; i < pairs; i++) ...[800, 820],
    ];

    test('RMSSD from valid differences', () {
      expect(CardioAnalysis.rmssd(alternating(20)), 20);
    });

    test('RMSSD drops artefacts and their differences', () {
      final rr = alternating(20)..insert(20, 2400);
      expect(CardioAnalysis.rmssd(rr), 20);
    });

    test('RMSSD drops jumps over 20 percent', () {
      final rr = alternating(20)..insert(20, 1200);
      // 1200 is a valid value but jumps by far more than 20 %.
      expect(CardioAnalysis.rmssd(rr), 20);
    });

    test('fewer than 30 differences give no value', () {
      expect(CardioAnalysis.rmssd(alternating(15)), isNull);
    });
  });

  group('CardioZones', () {
    test('without resting heart rate', () {
      final zones = CardioZones.compute(190);
      expect(zones[1], const CardioZone(number: 2, lowBpm: 114, highBpm: 133));
      expect(zones[0].highBpm, zones[1].lowBpm);
      expect(zones, hasLength(5));
    });

    test('Karvonen with resting heart rate', () {
      final zone2 = CardioZones.compute(190, 60)[1];
      expect((zone2.lowBpm, zone2.highBpm), (138, 151));
    });

    test('maximum above 230 counts as 230 so zone 5 stays valid', () {
      for (final rest in [null, 60]) {
        final zones = CardioZones.compute(250, rest);
        expect(zones.last.highBpm, 230);
        expect(zones, everyElement(_isValidTarget));
        expect(zones, CardioZones.compute(230, rest));
      }
    });

    test('from age', () {
      final max = CardioZones.maxHeartRateFor(30);
      expect(max, 187);
      final zone2 = CardioZones.compute(max)[1];
      expect((zone2.lowBpm, zone2.highBpm), (112, 131));
    });
  });

  group('CardioBucketer', () {
    final start = DateTime.utc(2026, 10, 18, 10);
    CardioDraft draft() =>
        CardioDraft(sessionId: 'a', startedAtUtc: start, warmupSeconds: 0);
    CardioSample sample(int seq, int seconds, int bpm, [List<int>? rr]) =>
        CardioSample(
          sequence: seq,
          atUtc: start.add(Duration(seconds: seconds)),
          bpm: bpm,
          rrIntervalsMs: rr ?? const [],
        );

    test('means per bucket, gaps become 0, open bucket stays open', () {
      final folded = CardioBucketer.fold(draft(), [
        sample(1, 1, 100),
        sample(2, 3, 111),
        sample(3, 6, 130),
        sample(4, 16, 140, [800]),
      ], nowUtc: start.add(const Duration(seconds: 17)));
      expect(folded.buckets, [106, 130, 0]);
      expect(folded.openCount, 1);
      expect(folded.rrIntervalsMs, [800]);
      expect(folded.lastSequence, 4);
      final later = CardioBucketer.fold(
        folded,
        const [],
        nowUtc: start.add(const Duration(seconds: 20)),
      );
      expect(later.buckets, [106, 130, 0, 140]);
    });

    test('time passing without samples finalizes zeros', () {
      final folded = CardioBucketer.fold(
        draft(),
        const [],
        nowUtc: start.add(const Duration(seconds: 12)),
      );
      expect(folded.buckets, [0, 0]);
    });

    test('ignores old sequences and out-of-range bpm becomes 0', () {
      var d = CardioBucketer.fold(draft(), [
        sample(1, 1, 300),
      ], nowUtc: start.add(const Duration(seconds: 6)));
      expect(d.buckets, [0]);
      d = CardioBucketer.fold(d, [
        sample(1, 7, 120),
      ], nowUtc: start.add(const Duration(seconds: 10)));
      expect(d.buckets, [0, 0]);
    });

    test('finish includes the partial bucket', () {
      final folded = CardioBucketer.fold(draft(), [
        sample(1, 1, 100),
        sample(2, 6, 120),
      ], nowUtc: start.add(const Duration(seconds: 7)));
      expect(
        CardioBucketer.finish(folded, start.add(const Duration(seconds: 8))),
        [100, 120],
      );
    });

    test('draft json round trip', () {
      final folded = CardioBucketer.fold(draft(), [
        sample(1, 1, 100, [700, 710]),
      ], nowUtc: start.add(const Duration(seconds: 2)));
      final back = CardioDraft.fromJson(
        Map<String, dynamic>.from(
          (folded
              .copyWith(
                targetZone: () =>
                    const CardioTargetZone(lowBpm: 100, highBpm: 120),
              )
              .toJson()),
        ),
      );
      expect(back.openSum, 100);
      expect(back.rrIntervalsMs, [700, 710]);
      expect(back.targetZone?.highBpm, 120);
    });
  });
}

/// Pausen im Entwurf und in der Einheit (#789).
void _pauseTests() {
  final start = DateTime.utc(2026, 10, 18, 10);

  test('Entwurf mit Pausen und offener Pause übersteht JSON', () {
    final draft = CardioDraft(
      sessionId: 'a',
      startedAtUtc: start,
      warmupSeconds: 0,
      pauses: const [CardioPause(startOffsetSeconds: 60, endOffsetSeconds: 90)],
      pausedAtUtc: start.add(const Duration(seconds: 200)),
    );
    final copy = CardioDraft.fromJson(draft.toJson());
    expect(copy.pauses, draft.pauses);
    expect(copy.pausedAtUtc, draft.pausedAtUtc);
    expect(copy.isPaused, isTrue);
    expect(
      copy.activeDurationAt(start.add(const Duration(seconds: 500))),
      const Duration(seconds: 170),
    );
    final legacy = draft.toJson()
      ..remove('pauses')
      ..remove('pausedAtUtc');
    expect(CardioDraft.fromJson(legacy).pauses, isEmpty);
    expect(CardioDraft.fromJson(legacy).isPaused, isFalse);
  });

  test('Pulsreihe endet beim Beenden in der Pause am Pausenbeginn', () {
    final draft = CardioDraft(
      sessionId: 'a',
      startedAtUtc: start,
      warmupSeconds: 0,
      buckets: const [100, 110, 120, 130],
      pausedAtUtc: start.add(const Duration(seconds: 12)),
    );
    expect(
      CardioBucketer.finish(draft, start.add(const Duration(seconds: 12))),
      [100, 110, 120],
    );
  });

  test('Dauer der Einheit ist die aktive Zeit', () {
    final session = CardioSession(
      sessionId: 'a',
      startedAtUtc: start,
      endedAtUtc: start.add(const Duration(minutes: 25)),
      heartRateBpm: const [],
      rrIntervalsMs: const [],
      pauses: const [
        CardioPause(startOffsetSeconds: 600, endOffsetSeconds: 740),
      ],
      createdAtUtc: start,
      updatedAtUtc: start,
    );
    expect(session.duration, const Duration(minutes: 22, seconds: 40));
    expect(session.pausedDuration, const Duration(minutes: 2, seconds: 20));
    expect(session.wallDuration, const Duration(minutes: 25));
    final copy = CardioSession.fromJson(session.toJson());
    expect(copy.pauses, session.pauses);
  });

  test('Pausenliste wie der Server prüfen', () {
    const ok = [
      CardioPause(startOffsetSeconds: 10, endOffsetSeconds: 20),
      CardioPause(startOffsetSeconds: 20, endOffsetSeconds: 30),
    ];
    expect(CardioPause.isValidList(ok, 40), isTrue);
    expect(CardioPause.isValidList(ok, 29), isFalse);
    expect(
      CardioPause.isValidList(const [
        CardioPause(startOffsetSeconds: 0, endOffsetSeconds: 5),
      ], 40),
      isFalse,
    );
    expect(
      CardioPause.isValidList(const [
        CardioPause(startOffsetSeconds: 10, endOffsetSeconds: 25),
        CardioPause(startOffsetSeconds: 20, endOffsetSeconds: 30),
      ], 40),
      isFalse,
    );
    // Mehr als 200 Pausen.
    expect(
      CardioPause.isValidList([
        for (var i = 0; i < 201; i++)
          CardioPause(
            startOffsetSeconds: 2 * i + 1,
            endOffsetSeconds: 2 * i + 2,
          ),
      ], 1000),
      isFalse,
    );
  });
}
