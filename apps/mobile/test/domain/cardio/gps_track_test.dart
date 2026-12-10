import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/cardio/gps_track.dart';

import '../../support/contract_fixture.dart';

Map<String, Object?> _fixture() => jsonDecode(
  File('../../contracts/fixtures/gps-track.json').readAsStringSync(),
) as Map<String, Object?>;

List<CardioPause> _pauses(Object? value) => [
  for (final item in fixtureList(value))
    CardioPause.fromJson(item! as Map<String, dynamic>),
];

GpsTrack _track(Object? value) =>
    GpsTrack.fromJson(value! as Map<String, dynamic>);

void main() {
  group('gps-track.json', () {
    for (final testCase in loadFixtureCases('gps-track.json')) {
      final name = testCase['name']! as String;
      final expected = testCase['expected']! as Map<String, Object?>;
      final track = _track(testCase['track']);
      final pauses = _pauses(testCase['pauses']);
      final type = CardioActivityType.fromWireName(testCase['activityType']);

      test('$name: Distanz, Höhe, Splits und Bestzeiten', () {
        final analysis = GpsTrackAnalysis.of(
          track: track,
          pauses: pauses,
          activityType: type,
          heartRateBpm: [
            for (final value in fixtureList(testCase['heartRateBpm']))
              (value! as num).toInt(),
          ],
          sampleIntervalSeconds: (testCase['sampleIntervalSeconds']! as num)
              .toInt(),
        );

        expect(analysis.timeline.segmentStarts, expected['segmentStarts']);
        expect(analysis.distanceMeters, expected['distanceMeters']);
        expect(analysis.elevationGainM, expected['elevationGainM']);
        expect(analysis.elevationLossM, expected['elevationLossM']);
        expect(analysis.splits, [
          for (final item in fixtureList(expected['splits']))
            CardioSplit.fromJson(item! as Map<String, dynamic>),
        ]);
        expect(analysis.bestEfforts, [
          for (final item in fixtureList(expected['bestEfforts']))
            CardioBestEffort.fromJson(item! as Map<String, dynamic>),
        ]);
        expect(GpsRouteSummary.of(track)?.toJson(), expected['routeSummary']);
      });

      test('$name: Live-Tempo', () {
        final timeline = GpsTrackTimeline(track, pauses);
        for (final live in fixtureList(testCase['live'])) {
          final item = live! as Map<String, Object?>;
          final now = (item['nowOffsetMs']! as num).toInt();
          final paused = item['paused']! as bool;
          final want = item['expected']! as Map<String, Object?>;
          final reason = '$name bei $now ms, Pause $paused';
          final pace = type.isCycling
              ? null
              : GpsLiveTempo.paceSecondsPerKm(
                  timeline,
                  nowOffsetMs: now,
                  paused: paused,
                );
          final speed = type.isCycling
              ? GpsLiveTempo.speedKmh(
                  timeline,
                  nowOffsetMs: now,
                  paused: paused,
                )
              : null;
          _expectClose(pace, want['paceSecondsPerKm'], reason);
          _expectClose(speed, want['speedKmh'], reason);
        }
      });
    }

    for (final item in fixtureList(_fixture()['routes'])) {
      final routeCase = item! as Map<String, Object?>;
      test('Routenzusammenfassung ${routeCase['name']}', () {
        final track = _track(routeCase['track']);
        expect(GpsRouteSummary.of(track)?.toJson(), routeCase['expected']);
      });
    }

    for (final item in fixtureList(_fixture()['thin'])) {
      final thinCase = item! as Map<String, Object?>;
      test('Ausdünnen ${thinCase['name']}', () {
        final track = _track(thinCase['track']);
        final pauses = _pauses(thinCase['pauses']);
        final maxPoints = (thinCase['maxPoints']! as num).toInt();
        final indices = GpsTrackThinning.keptIndices(track, pauses, maxPoints);
        expect(indices, thinCase['expectedIndices']);
        expect(GpsTrackThinning.thin(track, pauses, maxPoints).points, [
          for (final index in indices) track.points[index],
        ]);
      });
    }
  });

  group('GpsTrack', () {
    test('Spaltenform hin und zurück, ohne Höhe null', () {
      final track = GpsTrack.fromColumns(
        offsetsMs: [0, 1000],
        latitudesE6: [52500000, 52500100],
        longitudesE6: [13400000, 13400000],
      );
      expect(track.toJson()['altitudesDm'], isNull);
      expect(GpsTrack.fromJson(track.toJson()).points, track.points);

      final withAltitude = GpsTrack.fromColumns(
        offsetsMs: [0, 1000],
        latitudesE6: [52500000, 52500100],
        longitudesE6: [13400000, 13400000],
        altitudesDm: [null, 351],
      );
      expect(withAltitude.toJson()['altitudesDm'], [null, 351]);
      expect(withAltitude.points.last.altitudeM, 35.1);
    });

    test('unterschiedlich lange Spalten werden abgelehnt', () {
      expect(
        () => GpsTrack.fromColumns(
          offsetsMs: [0, 1000],
          latitudesE6: [52500000],
          longitudesE6: [13400000, 13400000],
        ),
        throwsArgumentError,
      );
    });

    test('Zeitachse wächst live wie neu aufgebaut', () {
      final testCase = loadFixtureCases('gps-track.json').first;
      final track = _track(testCase['track']);
      final pauses = _pauses(testCase['pauses']);
      final whole = GpsTrackTimeline(track, pauses);
      final live = GpsTrackTimeline(GpsTrack(track.points.take(10)), pauses)
        ..append(track.points.skip(10), pauses);
      expect(live.segmentStarts, whole.segmentStarts);
      expect(live.distanceMeters, whole.distanceMeters);
      expect(live.activeSeconds, whole.activeSeconds);
    });

    test('Kilometerzeiten entsprechen den Splits', () {
      final testCase = loadFixtureCases('gps-track.json').first;
      final splits = fixtureList(
        (testCase['expected']! as Map<String, Object?>)['splits'],
      );
      final timeline = GpsTrackTimeline(
        _track(testCase['track']),
        _pauses(testCase['pauses']),
      );
      for (var kilometer = 1; kilometer <= 2; kilometer++) {
        expect(
          timeline.kilometerSeconds(kilometer),
          (splits[kilometer - 1]! as Map<String, Object?>)['activeSeconds'],
        );
      }
      expect(timeline.kilometerSeconds(3), isNull);
    });
  });

  group('Bestzeit', () {
    const effort = CardioBestEffort(
      distanceM: 5000,
      seconds: 1498,
      startOffsetSeconds: 60,
    );

    test('ohne frühere Bestzeit neu', () {
      expect(effort.isPersonalBest(const []), isTrue);
    });

    test('schneller als jede frühere derselben Distanz', () {
      expect(
        effort.isPersonalBest(const [
          CardioBestEffort(
            distanceM: 5000,
            seconds: 1510,
            startOffsetSeconds: 0,
          ),
          CardioBestEffort(
            distanceM: 1000,
            seconds: 250,
            startOffsetSeconds: 0,
          ),
        ]),
        isTrue,
      );
    });

    test('gleich schnell ist keine neue Bestzeit', () {
      expect(
        effort.isPersonalBest(const [
          CardioBestEffort(
            distanceM: 5000,
            seconds: 1498,
            startOffsetSeconds: 0,
          ),
        ]),
        isFalse,
      );
    });
  });

  test('Bestzeit-Distanzen je Sportart', () {
    expect(GpsTrackAnalysis.bestEffortDistances(CardioActivityType.running), [
      1000,
      5000,
      10000,
      21097,
      42195,
    ]);
    expect(
      GpsTrackAnalysis.bestEffortDistances(CardioActivityType.outdoorCycling),
      [10000, 20000, 40000],
    );
    expect(
      GpsTrackAnalysis.bestEffortDistances(CardioActivityType.hiking),
      isEmpty,
    );
    expect(
      GpsTrackAnalysis.bestEffortDistances(CardioActivityType.walking),
      isEmpty,
    );
  });
}

void _expectClose(double? actual, Object? expected, String reason) {
  if (expected == null) {
    expect(actual, isNull, reason: reason);
    return;
  }
  expect(actual, closeTo((expected as num).toDouble(), 1e-6), reason: reason);
}
