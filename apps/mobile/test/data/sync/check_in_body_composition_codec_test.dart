import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/local/local_mutation.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_payload_codec.dart';
import 'package:gainer_mobile/domain/models/body/body_tracking.dart';

const _id = '22222222-2222-4222-8222-222222222222';

LocalMutation _mutation(LocalMutationOperation operation, Object? body) =>
    LocalMutation(
      mutationId: '33333333-3333-4333-8333-333333333333',
      accountId: '11111111-1111-4111-8111-111111111111',
      aggregateType: 'daily-check-in',
      aggregateId: _id,
      sequence: 1,
      status: LocalMutationStatus.pending,
      createdAtUtc: DateTime.utc(2026),
      operation: operation,
      baseVersion: 2,
      body: body,
    );

Map<String, Object?> _values(Map<String, dynamic> body) {
  final payload = SyncPayloadCodec.serverPayload(
    _mutation(LocalMutationOperation.update, body),
    body,
    2,
  ) as Map<String, Object?>;
  return payload['values'] as Map<String, Object?>;
}

void main() {
  test('Körperfett und fettfreie Masse überstehen Pull, Modell und Push', () {
    final snapshot =
        SyncPayloadCodec.normalizeSnapshot('DailyCheckIn', {
              'checkInId': _id,
              'localDate': '2026-12-01',
              'version': 2,
              'values': {
                'weightKg': 81.55,
                'bodyFatPercent': 23.0,
                'leanBodyMassKg': 62.79,
              },
              'createdAtUtc': '2026-12-01T10:06:00Z',
              'updatedAtUtc': '2026-12-01T10:06:00Z',
            })!
            as Map<String, dynamic>;

    final checkIn = DailyCheckIn.fromJson(snapshot);
    expect(checkIn.bodyFatPercent, 23.0);
    expect(checkIn.leanBodyMassKg, 62.79);

    final values = _values(checkIn.toJson());
    expect(values['bodyFatPercent'], 23.0);
    expect(values['leanBodyMassKg'], 62.79);
  });

  test('ohne Messung fehlen die Werte, statt als 0 gesendet zu werden', () {
    final checkIn = DailyCheckIn.fromJson({
      'localDate': '2026-12-01',
      'weightKg': 81.55,
      'bodyFatPercent': null,
      'createdAtUtc': '2026-12-01T10:06:00Z',
      'updatedAtUtc': '2026-12-01T10:06:00Z',
    });
    expect(checkIn.bodyFatPercent, isNull);
    expect(checkIn.toJson().containsKey('bodyFatPercent'), isFalse);

    final values = _values(checkIn.toJson());
    expect(values.containsKey('bodyFatPercent'), isFalse);
    expect(values.containsKey('leanBodyMassKg'), isFalse);
  });
}
