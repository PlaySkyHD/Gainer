import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/cardio/watch_recording.dart';

/// Aufzeichnung der Uhr (#845) wie `GainerWatchRecording` (Swift); synthetische
/// Orte am Nullpunkt, keine echten Standortdaten.
Map<String, Object?> watchRecordingJson({
  String id = '6F9619FF-8B86-D011-B42D-00C04FC964FF',
  String activityType = 'Running',
  bool trackRecorded = true,
  int points = 101,
  int? endedAfterMs = 335000,
}) {
  const start = 1800000000000;
  return {
    'schemaVersion': 1,
    'id': id,
    'activityType': activityType,
    'startedAtMs': start,
    'endedAtMs': endedAfterMs == null ? null : start + endedAfterMs,
    'checkpointAtMs': start,
    'pauses': [
      [120, 150],
    ],
    'trackRecorded': trackRecorded,
    // 10 m nach Norden alle 3 s, in der Pause (120–150 s) keine Punkte.
    'offsetsMs': [
      for (var i = 0; i < points; i++)
        i * 3000 + (i * 3000 >= 120000 ? 30000 : 0),
    ],
    'latitudesE6': [for (var i = 0; i < points; i++) i * 90],
    'longitudesE6': [for (var i = 0; i < points; i++) 0],
    'altitudesDm': [for (var i = 0; i < points; i++) null],
    'segmentStarts': const <int>[],
    'heartRate': [
      for (var second = 0; second < 300; second += 5)
        if (second < 120 || second >= 150) [second * 1000, 140],
    ],
    'activeEnergyKcal': 86.6,
    'distanceMeters': 1234.0,
  };
}

void main() {
  test('Lauf mit Strecke wird wie am iPhone zur Einheit', () {
    final recording = WatchRecording.tryParse(watchRecordingJson())!;
    final (:saved, :track) = recording.toSession(sensorName: 'Apple Watch');

    expect(saved.sessionId, '6f9619ff-8b86-d011-b42d-00c04fc964ff');
    expect(saved.activityType, CardioActivityType.running);
    expect(saved.source, isNull);
    expect(saved.sensorName, 'Apple Watch');
    expect(saved.energyKcal, 87);
    expect(saved.energyMethod, UnitEnergyMethod.watch);
    expect(saved.trackRecorded, isTrue);
    // 100 Abschnitte à 10 m, einer davon über die Pause.
    expect(saved.distanceKm, closeTo(0.99, 0.005));
    expect(track!.length, 101);
    expect(saved.heartRateBpm.where((bpm) => bpm == 140), isNotEmpty);
  });

  test('ohne Strecke gilt die Distanz der Uhr', () {
    final recording = WatchRecording.tryParse(
      watchRecordingJson(trackRecorded: false),
    )!;
    final (:saved, :track) = recording.toSession(sensorName: 'Apple Watch');

    expect(track, isNull);
    expect(saved.trackRecorded, isFalse);
    expect(saved.distanceKm, 1.234);
  });

  test(
    'offene, zu lange, fremde und widersprüchliche Dateien sind unlesbar',
    () {
      final columns = watchRecordingJson()..['longitudesE6'] = [0];
      final cases = {
        'offen': watchRecordingJson(endedAfterMs: null),
        'über 24 h': watchRecordingJson(endedAfterMs: 24 * 3600000 + 1000),
        'Indoor-Sportart': watchRecordingJson(activityType: 'IndoorCycling'),
        'Spalten ungleich lang': columns,
        'neueres Schema': watchRecordingJson()..['schemaVersion'] = 2,
      };
      for (final MapEntry(:key, :value) in cases.entries) {
        final decoded = jsonDecode(jsonEncode(value));
        expect(WatchRecording.tryParse(decoded), isNull, reason: key);
        expect(WatchRecording.idOf(decoded), isNotNull, reason: key);
      }
    },
  );

  test('ID ohne UUID-Format hat keine ID', () {
    expect(WatchRecording.idOf(watchRecordingJson(id: '../outside')), isNull);
  });
}
