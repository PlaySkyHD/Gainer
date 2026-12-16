import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/local/local_mutation.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_payload_codec.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';

const _id = '22222222-2222-4222-8222-222222222222';

LocalMutation _mutation(LocalMutationOperation operation, Object? body) =>
    LocalMutation(
      mutationId: '33333333-3333-4333-8333-333333333333',
      accountId: '11111111-1111-4111-8111-111111111111',
      aggregateType: 'cardio-session',
      aggregateId: _id,
      sequence: 1,
      status: LocalMutationStatus.pending,
      createdAtUtc: DateTime.utc(2026),
      operation: operation,
      baseVersion: 2,
      body: body,
    );

void main() {
  test('energy keeps its method; a stored state without method gets the '
      'implied one', () {
    final snapshot =
        SyncPayloadCodec.normalizeSnapshot('CardioSession', {
              'sessionId': _id,
              'version': 2,
              'activityType': 'IndoorCycling',
              'startedAtUtc': '2026-10-18T10:00:00Z',
              'endedAtUtc': '2026-10-18T10:30:00Z',
              'sampleIntervalSeconds': 5,
              'heartRateBpm': [100],
              'rrIntervalsMs': <int>[],
              'energyKcal': 295,
              'energyMethod': 'power',
              'energyAlgorithm': 'unit-energy-v1',
              'createdAtUtc': '2026-10-18T10:31:00Z',
              'updatedAtUtc': '2026-10-18T10:31:00Z',
            })!
            as Map<String, dynamic>;
    final session = CardioSession.fromJson(snapshot);
    expect(session.energyMethod, UnitEnergyMethod.power);
    expect(session.energyAlgorithm, 'unit-energy-v1');
    final body = session.toJson();
    final sent =
        (SyncPayloadCodec.serverPayload(
                  _mutation(LocalMutationOperation.update, body),
                  body,
                  2,
                )!
                as Map<String, Object?>)['session']!
            as Map<String, Object?>;
    expect(sent['energyKcal'], 295);
    expect(sent['energyMethod'], 'power');
    expect(sent['energyAlgorithm'], 'unit-energy-v1');

    final imported = CardioSession.fromJson({
      ...snapshot,
      'energyMethod': null,
      'energyAlgorithm': null,
      'source': 'healthKit',
    });
    expect(
      imported.energy,
      const UnitEnergyValue(energyKcal: 295, method: UnitEnergyMethod.imported),
    );
    final manual = CardioSession.fromJson({...snapshot, 'energyMethod': null});
    expect(manual.energyMethod, UnitEnergyMethod.manual);
    expect(manual.energyAlgorithm, isNull);
  });

  test('a logged session keeps its source and average heart rate', () {
    final snapshot =
        SyncPayloadCodec.normalizeSnapshot('CardioSession', {
              'sessionId': _id,
              'version': 1,
              'activityType': 'Running',
              'startedAtUtc': '2026-10-18T10:00:00Z',
              'endedAtUtc': '2026-10-18T10:30:00Z',
              'sampleIntervalSeconds': 5,
              'heartRateBpm': <int>[],
              'rrIntervalsMs': <int>[],
              'distanceKm': 5,
              'averageHeartRateBpm': 140,
              'source': 'manual',
              'sourceName': 'Claude',
              'createdAtUtc': '2026-10-18T10:31:00Z',
              'updatedAtUtc': '2026-10-18T10:31:00Z',
            })!
            as Map<String, dynamic>;
    final session = CardioSession.fromJson(snapshot);
    expect(session.source, CardioSessionSource.manual);
    expect(session.isLoggedByAssistant, isTrue);
    expect(session.isImportedFromHealth, isFalse);
    expect(session.averageHeartRateBpm, 140);

    // Eine Notiz in der App ändert Herkunft und Ø-Puls nicht.
    final body = session.copyWith(notes: () => 'locker').toJson();
    final sent =
        (SyncPayloadCodec.serverPayload(
                  _mutation(LocalMutationOperation.update, body),
                  body,
                  1,
                )!
                as Map<String, Object?>)['session']!
            as Map<String, Object?>;
    expect(sent['averageHeartRateBpm'], 140);
    expect(sent['source'], 'manual');
    expect(sent['sourceName'], 'Claude');
    expect(sent['notes'], 'locker');

    // Ohne Ø-Puls fehlt der Schlüssel.
    final recorded = CardioSession.fromJson({
      ...snapshot,
      'averageHeartRateBpm': null,
      'source': null,
      'sourceName': null,
    }).toJson();
    final plain =
        (SyncPayloadCodec.serverPayload(
                  _mutation(LocalMutationOperation.update, recorded),
                  recorded,
                  1,
                )!
                as Map<String, Object?>)['session']!
            as Map<String, Object?>;
    expect(plain.containsKey('averageHeartRateBpm'), isFalse);
  });

  test('server snapshot round trips into a save payload', () {
    final snapshot =
        SyncPayloadCodec.normalizeSnapshot('CardioSession', {
              'sessionId': _id,
              'version': 2,
              'activityType': 'IndoorCycling',
              'startedAtUtc': '2026-10-18T10:00:00Z',
              'endedAtUtc': '2026-10-18T10:30:00Z',
              'targetZone': {'lowBpm': 120, 'highBpm': 140},
              'sampleIntervalSeconds': 5,
              'heartRateBpm': [100, 0, 130],
              'rrIntervalsMs': [800, 810],
              'distanceKm': 14.2,
              'createdAtUtc': '2026-10-18T10:31:00Z',
              'updatedAtUtc': '2026-10-18T10:31:00Z',
            })!
            as Map<String, dynamic>;
    expect(snapshot.containsKey('version'), isFalse);
    expect(snapshot['sessionId'], _id);

    final update = _mutation(LocalMutationOperation.update, snapshot);
    expect(
      SyncPayloadCodec.serverOperation(update, snapshot),
      'saveCardioSession',
    );
    final payload = SyncPayloadCodec.serverPayload(
      update,
      snapshot,
      2,
    ) as Map<String, Object?>;
    expect(payload['baseVersion'], 2);
    final session = payload['session'] as Map<String, Object?>;
    expect(session['distanceKm'], 14.2);
    expect(session['heartRateBpm'], [100, 0, 130]);
    expect(session.containsKey('notes'), isFalse);
    expect(session.containsKey('createdAtUtc'), isFalse);
    expect(session.containsKey('updatedAtUtc'), isFalse);
  });

  test('a treadmill session keeps its incline through snapshot, local copy '
      'and save payload; without incline the field is absent', () {
    Map<String, Object?> sent(Map<String, Object?> body) =>
        (SyncPayloadCodec.serverPayload(
                  _mutation(LocalMutationOperation.update, body),
                  body,
                  2,
                )!
                as Map<String, Object?>)['session']!
            as Map<String, Object?>;
    final snapshot =
        SyncPayloadCodec.normalizeSnapshot('CardioSession', {
              'sessionId': _id,
              'version': 2,
              'activityType': 'Treadmill',
              'startedAtUtc': '2026-10-18T10:00:00Z',
              'endedAtUtc': '2026-10-18T10:30:00Z',
              'sampleIntervalSeconds': 5,
              'heartRateBpm': [100],
              'rrIntervalsMs': <int>[],
              'distanceKm': 5,
              'inclinePercent': 2.5,
              'createdAtUtc': '2026-10-18T10:31:00Z',
              'updatedAtUtc': '2026-10-18T10:31:00Z',
            })!
            as Map<String, dynamic>;
    final session = CardioSession.fromJson(snapshot);
    expect(session.activityType, CardioActivityType.treadmill);
    expect(session.inclinePercent, 2.5);

    final payload = sent(session.toJson());
    expect(payload['activityType'], 'Treadmill');
    expect(payload['inclinePercent'], 2.5);

    final cleared = session.copyWith(inclinePercent: () => null);
    expect(sent(cleared.toJson()).containsKey('inclinePercent'), isFalse);
  });

  test('a session with a GPS track sends its track values; one without '
      'none (#823)', () {
    Map<String, Object?> sent(Map<String, Object?> extra) {
      final snapshot =
          SyncPayloadCodec.normalizeSnapshot('CardioSession', {
                'sessionId': _id,
                'version': 2,
                'activityType': 'Running',
                'startedAtUtc': '2026-10-18T10:00:00Z',
                'endedAtUtc': '2026-10-18T10:30:00Z',
                'sampleIntervalSeconds': 5,
                'heartRateBpm': [140],
                'rrIntervalsMs': <int>[],
                'distanceKm': 1.2,
                'createdAtUtc': '2026-10-18T10:31:00Z',
                'updatedAtUtc': '2026-10-18T10:31:00Z',
                ...extra,
              })!
              as Map<String, dynamic>;
      // Wie beim Speichern: Der lokale Stand geht über `toJson` in die Outbox.
      final body = CardioSession.fromJson(snapshot).toJson();
      return (SyncPayloadCodec.serverPayload(
                _mutation(LocalMutationOperation.update, body),
                body,
                2,
              )!
              as Map<String, Object?>)['session']!
          as Map<String, Object?>;
    }

    final withTrack = sent({
      'trackRecorded': true,
      'elevationGainM': 12,
      'elevationLossM': 9,
      'splits': [
        {
          'index': 1,
          'distanceM': 1000,
          'activeSeconds': 300,
          'elevationGainM': 10,
          'elevationLossM': 8,
          'averageHeartRateBpm': 150,
        },
        {'index': 2, 'distanceM': 200, 'activeSeconds': 62},
      ],
      'bestEfforts': [
        {'distanceM': 1000, 'seconds': 300, 'startOffsetSeconds': 0},
      ],
    });
    expect(withTrack['trackRecorded'], isTrue);
    expect(withTrack['elevationGainM'], 12);
    expect(withTrack['elevationLossM'], 9);
    expect(withTrack['splits'], [
      {
        'index': 1,
        'distanceM': 1000,
        'activeSeconds': 300,
        'elevationGainM': 10,
        'elevationLossM': 8,
        'averageHeartRateBpm': 150,
      },
      {'index': 2, 'distanceM': 200, 'activeSeconds': 62},
    ]);
    expect(withTrack['bestEfforts'], [
      {'distanceM': 1000, 'seconds': 300, 'startOffsetSeconds': 0},
    ]);

    // Ohne Strecke fehlen die Felder; der Server behält dann seine Werte.
    final withoutTrack = sent({});
    for (final key in [
      'trackRecorded',
      'elevationGainM',
      'elevationLossM',
      'splits',
      'bestEfforts',
    ]) {
      expect(withoutTrack.containsKey(key), isFalse, reason: key);
    }
  });

  test(
    'pauses survive the snapshot round trip; without pauses none are sent',
    () {
      Map<String, Object?> sessionPayload(Map<String, Object?> extra) {
        final snapshot =
            SyncPayloadCodec.normalizeSnapshot('CardioSession', {
                  'sessionId': _id,
                  'version': 2,
                  'activityType': 'IndoorCycling',
                  'startedAtUtc': '2026-10-18T10:00:00Z',
                  'endedAtUtc': '2026-10-18T10:25:00Z',
                  'sampleIntervalSeconds': 5,
                  'heartRateBpm': [130],
                  'rrIntervalsMs': <int>[],
                  'createdAtUtc': '2026-10-18T10:31:00Z',
                  'updatedAtUtc': '2026-10-18T10:31:00Z',
                  ...extra,
                })!
                as Map<String, dynamic>;
        final update = _mutation(LocalMutationOperation.update, snapshot);
        final payload = SyncPayloadCodec.serverPayload(
          update,
          snapshot,
          2,
        ) as Map<String, Object?>;
        return payload['session']! as Map<String, Object?>;
      }

      final pauses = [
        {'startOffsetSeconds': 600, 'endOffsetSeconds': 740},
      ];
      expect(sessionPayload({'pauses': pauses})['pauses'], pauses);
      // Ohne Feld behält der Server gespeicherte Pausen (alte Clients).
      expect(sessionPayload({}).containsKey('pauses'), isFalse);
    },
  );

  test('delete sends id and base version', () {
    final delete = _mutation(LocalMutationOperation.delete, {'sessionId': _id});
    expect(SyncPayloadCodec.serverOperation(delete, {}), 'deleteCardioSession');
    expect(SyncPayloadCodec.serverPayload(delete, {}, 2), {
      'sessionId': _id,
      'baseVersion': 2,
    });
  });

  test('recovery values are sent and survive the snapshot round trip', () {
    final snapshot =
        SyncPayloadCodec.normalizeSnapshot('CardioSession', {
              'sessionId': _id,
              'version': 2,
              'activityType': 'IndoorCycling',
              'startedAtUtc': '2026-10-18T10:00:00Z',
              'endedAtUtc': '2026-10-18T10:30:00Z',
              'sampleIntervalSeconds': 5,
              'heartRateBpm': [100, 130],
              'recoveryStartBpm': 152,
              'recoveryEndBpm': 124,
              'createdAtUtc': '2026-10-18T10:31:00Z',
              'updatedAtUtc': '2026-10-18T10:31:00Z',
            })!
            as Map<String, dynamic>;
    final payload = SyncPayloadCodec.serverPayload(
      _mutation(LocalMutationOperation.update, snapshot),
      snapshot,
      2,
    ) as Map<String, Object?>;
    final session = payload['session'] as Map<String, Object?>;
    expect(session['recoveryStartBpm'], 152);
    expect(session['recoveryEndBpm'], 124);
  });

  test('check-in snapshot values keep resting heart rate and HRV', () {
    final snapshot =
        SyncPayloadCodec.normalizeSnapshot('DailyCheckIn', {
              'checkInId': _id,
              'localDate': '2026-10-12',
              'version': 3,
              'values': {
                'weightKg': 71,
                'restingHeartRateBpm': 58,
                'restingHrvMs': 52,
              },
              'createdAtUtc': '2026-10-12T07:00:00Z',
              'updatedAtUtc': '2026-10-12T07:00:00Z',
            })!
            as Map<String, dynamic>;
    expect(snapshot['restingHeartRateBpm'], 58);
    expect(snapshot['restingHrvMs'], 52);
    expect(snapshot['localDate'], '2026-10-12');
  });
}
