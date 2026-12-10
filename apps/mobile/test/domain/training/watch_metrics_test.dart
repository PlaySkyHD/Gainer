import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_draft.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_pause.dart';
import 'package:gainer_mobile/domain/models/training/watch_metrics.dart';

final _start = DateTime.utc(2026, 12, 10, 12);

DateTime _at(int seconds) => _start.add(Duration(seconds: seconds));

WatchMetricsReading _reading(int seconds, {double? kcal, double? meters}) =>
    WatchMetricsReading(
      sessionId: 'c1',
      atUtc: _at(seconds),
      activeEnergyKcal: kcal,
      distanceMeters: meters,
    );

double _always(DateTime _, DateTime _) => 1;

CardioDraft _draft({
  List<CardioPause> pauses = const [],
  DateTime? pausedAtUtc,
  WatchMetrics? watchMetrics,
}) => CardioDraft(
  sessionId: 'c1',
  startedAtUtc: _start,
  warmupSeconds: 0,
  pauses: pauses,
  pausedAtUtc: pausedAtUtc,
  watchMetrics: watchMetrics,
);

WatchMetrics _countAll(
  List<WatchMetricsReading> readings, {
  WatchActiveShare activeShare = _always,
  WatchMetrics? from,
}) => readings.fold(
  from ?? WatchMetrics.start(_start),
  (metrics, reading) => metrics.count(reading, activeShare: activeShare),
);

void main() {
  group('WatchMetrics.count', () {
    test('Pause von 600 bis 900 s zählt nicht: 120 kcal', () {
      final draft = _draft(
        pauses: const [
          CardioPause(startOffsetSeconds: 600, endOffsetSeconds: 900),
        ],
      );

      final metrics = _countAll([
        _reading(600, kcal: 80),
        _reading(900, kcal: 95),
        _reading(1200, kcal: 135),
      ], activeShare: draft.activeShare);

      expect(metrics.energyKcal, closeTo(120, 1e-9));
    });

    test('Pausenbeginn zwischen zwei Ständen zählt die Hälfte: 85 kcal', () {
      final draft = _draft(pausedAtUtc: _at(610));

      final metrics = _countAll([
        _reading(600, kcal: 80),
        _reading(620, kcal: 90),
      ], activeShare: draft.activeShare);

      expect(metrics.energyKcal, closeTo(85, 1e-9));
    });

    test('Neustart der Uhrsitzung beginnt einen neuen Abschnitt: 150 kcal', () {
      final metrics = _countAll([
        _reading(600, kcal: 120),
        _reading(660, kcal: 10),
        _reading(720, kcal: 30),
      ]);

      expect(metrics.energyKcal, closeTo(150, 1e-9));
    });

    test('Ein nicht neuerer Stand ändert nichts', () {
      final counted = _countAll([_reading(600, kcal: 120)]);

      final same = counted.count(
        _reading(600, kcal: 130),
        activeShare: _always,
      );
      final older = counted.count(
        _reading(590, kcal: 200),
        activeShare: _always,
      );

      expect(identical(same, counted), isTrue);
      expect(identical(older, counted), isTrue);
      expect(counted.energyKcal, 120);
    });

    test('Werte ohne Distanz lassen die Distanz leer', () {
      final metrics = _countAll([
        _reading(300, kcal: 40),
        _reading(600, kcal: 90),
      ]);

      expect(metrics.energyKcal, closeTo(90, 1e-9));
      expect(metrics.distanceMeters, isNull);
      expect(metrics.distanceKm, isNull);
    });

    test('Ein fortgesetztes Training zählt ab seiner Energie weiter', () {
      final metrics = _countAll([
        _reading(600, kcal: 40),
      ], from: WatchMetrics.start(_start, energyKcal: 200));

      expect(metrics.energyKcal, closeTo(240, 1e-9));
    });

    test('Ein Ausgangsstand zählt nicht, nur der Zuwachs danach', () {
      final resumed = WatchMetrics.start(
        _start,
        energyKcal: 200,
      ).baseline(_reading(600, kcal: 200, meters: 900));
      expect(resumed.energyKcal, 200);
      expect(resumed.distanceMeters, isNull);
      // Ein älterer Stand ändert den Ausgangsstand nicht mehr.
      expect(
        identical(resumed.baseline(_reading(500, kcal: 190)), resumed),
        isTrue,
      );

      final continued = _countAll([
        _reading(1200, kcal: 240, meters: 1400),
      ], from: resumed);
      final restarted = _countAll([_reading(1200, kcal: 40)], from: resumed);

      expect(continued.energyKcal, closeTo(240, 1e-9));
      expect(continued.distanceMeters, closeTo(500, 1e-9));
      expect(restarted.energyKcal, closeTo(240, 1e-9));
    });

    test('Energie und Distanz zählen unabhängig voneinander', () {
      final metrics = _countAll([
        _reading(300, kcal: 30),
        _reading(600, kcal: 60, meters: 800),
        _reading(900, meters: 1500),
      ]);

      expect(metrics.energyKcal, closeTo(60, 1e-9));
      expect(metrics.distanceMeters, closeTo(1500, 1e-9));
    });
  });

  group('WatchMetrics Speichern', () {
    test('rundet Energie auf ganze kcal und Distanz auf den Meter', () {
      final metrics = WatchMetrics(
        sinceUtc: _start,
        energyKcal: 211.6,
        distanceMeters: 3421.4,
      );

      expect(metrics.roundedEnergyKcal, 212);
      expect(metrics.distanceKm, 3.421);
    });

    test('gerundet 0 m gilt als keine Distanz', () {
      final metrics = WatchMetrics(
        sinceUtc: _start,
        energyKcal: 10,
        distanceMeters: 0.4,
      );

      expect(metrics.distanceKm, isNull);
    });

    test('JSON-Rundreise zählt nach einem App-Neustart weiter: 140 kcal', () {
      final counted = _countAll([_reading(600, kcal: 120, meters: 1000)]);

      final restored = WatchMetrics.fromJson(counted.toJson())!;
      final next = restored.count(
        _reading(660, kcal: 140, meters: 1100),
        activeShare: _always,
      );

      expect(restored, counted);
      expect(next.energyKcal, closeTo(140, 1e-9));
      expect(next.distanceMeters, closeTo(1100, 1e-9));
    });

    test('fremdes JSON ergibt keinen Stand', () {
      expect(WatchMetrics.fromJson(null), isNull);
      expect(WatchMetrics.fromJson('x'), isNull);
      expect(WatchMetrics.fromJson(<String, dynamic>{}), isNull);
      final negative = WatchMetrics.fromJson(<String, dynamic>{
        'sinceUtc': _start.toIso8601String(),
        'energyKcal': -5,
      });
      expect(negative?.energyKcal, isNull);
    });
  });

  group('CardioDraft.activeShare', () {
    test('ohne Pause ist alles aktiv', () {
      expect(_draft().activeShare(_at(0), _at(600)), 1);
    });

    test('abgeschlossene Pause zählt nicht', () {
      final draft = _draft(
        pauses: const [
          CardioPause(startOffsetSeconds: 600, endOffsetSeconds: 900),
        ],
      );

      expect(draft.activeShare(_at(600), _at(900)), 0);
      expect(draft.activeShare(_at(500), _at(1000)), closeTo(0.4, 1e-9));
    });

    test('offene Pause zählt bis jetzt nicht', () {
      final draft = _draft(pausedAtUtc: _at(610));

      expect(draft.activeShare(_at(600), _at(620)), closeTo(0.5, 1e-9));
      expect(draft.activeShare(_at(620), _at(700)), 0);
    });

    test('ohne Zeitraum gilt der Pausenzustand', () {
      final draft = _draft(pausedAtUtc: _at(610));

      expect(draft.activeShare(_at(600), _at(600)), 1);
      expect(draft.activeShare(_at(700), _at(650)), 0);
    });

    test('Entwurf sichert die Uhrwerte, alter Entwurf hat keine', () {
      final draft = _draft(watchMetrics: _countAll([_reading(600, kcal: 120)]));

      final restored = CardioDraft.fromJson(draft.toJson());
      final legacy = CardioDraft.fromJson(_draft().toJson());

      expect(restored.watchMetrics, draft.watchMetrics);
      expect(_draft().toJson().containsKey('watchMetrics'), isFalse);
      expect(legacy.watchMetrics, isNull);
    });
  });
}
