import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/local/local_mutation.dart';
import 'package:gainer_mobile/data/repositories/sync/local_conflict_recovery.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_payload_codec.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_protocol.dart';
import 'package:gainer_mobile/domain/models/training/unknown_wire_value_exception.dart';

const _accountId = '11111111-1111-4111-8111-111111111111';
const _settingsId = '22222222-2222-4222-8222-222222222222';

LocalMutation _mutation(LocalMutationOperation operation, Object? body) =>
    LocalMutation(
      mutationId: '33333333-3333-4333-8333-333333333333',
      accountId: _accountId,
      aggregateType: trainingRestSettingsAggregateType,
      aggregateId: _settingsId,
      sequence: 1,
      status: LocalMutationStatus.pending,
      createdAtUtc: DateTime.utc(2026),
      operation: operation,
      baseVersion: 2,
      body: body,
    );

Map<String, dynamic> _snapshot({Object? warmup = 90, Object? normal = 180}) => {
  'trainingRestSettingsId': _settingsId,
  'warmupRestSeconds': warmup,
  'normalRestSeconds': normal,
  'createdAtUtc': '2026-12-05T08:00:00Z',
  'updatedAtUtc': '2026-12-05T09:00:00Z',
  'version': 3,
};

void main() {
  test('Protokoll 12 kennt die Pausenvorgaben', () {
    expect(nativeSyncProtocolVersion, greaterThanOrEqualTo(12));
    expect(
      SyncPayloadCodec.aggregateTypeForResource('TrainingRestSettings'),
      trainingRestSettingsAggregateType,
    );
  });

  test('sendet nur das genannte Feld mit ID und Basis', () {
    final body = <String, dynamic>{'warmupRestSeconds': 90};
    for (final operation in [
      LocalMutationOperation.create,
      LocalMutationOperation.update,
    ]) {
      final mutation = _mutation(operation, body);
      expect(
        SyncPayloadCodec.serverOperation(mutation, body),
        'saveTrainingRestSettings',
      );
      expect(SyncPayloadCodec.serverPayload(mutation, body, 0), {
        'trainingRestSettingsId': _settingsId,
        'baseVersion': 0,
        'warmupRestSeconds': 90,
      });
    }
  });

  test('sendet beide Felder nur, wenn beide genannt sind; nichts anderes', () {
    final body = <String, dynamic>{
      'normalRestSeconds': 240,
      'warmupRestSeconds': 60,
      'createdAtUtc': '2026-12-05T08:00:00Z',
    };
    expect(
      SyncPayloadCodec.serverPayload(
        _mutation(LocalMutationOperation.update, body),
        body,
        4,
      ),
      {
        'trainingRestSettingsId': _settingsId,
        'baseVersion': 4,
        'warmupRestSeconds': 60,
        'normalRestSeconds': 240,
      },
    );
  });

  test('der Snapshot wird zur flachen Arbeitskopie', () {
    expect(
      SyncPayloadCodec.normalizeSnapshot('TrainingRestSettings', _snapshot()),
      {
        'warmupRestSeconds': 90,
        'normalRestSeconds': 180,
        'suggestionsAsPreviousValues': true,
        'showSuggestionHint': true,
        'createdAtUtc': '2026-12-05T08:00:00Z',
        'updatedAtUtc': '2026-12-05T09:00:00Z',
      },
    );
  });

  test('Trainingsvorgaben: Schalter aus dem Snapshot, fehlend an', () {
    final snapshot = {
      ..._snapshot(),
      'suggestionsAsPreviousValues': false,
      'showSuggestionHint': true,
    };
    final normalized = SyncPayloadCodec.normalizeSnapshot(
      'TrainingRestSettings',
      snapshot,
    ) as Map<String, Object?>;
    expect(normalized['suggestionsAsPreviousValues'], isFalse);
    expect(normalized['showSuggestionHint'], isTrue);
    expect(
      () => SyncPayloadCodec.normalizeSnapshot('TrainingRestSettings', {
        ..._snapshot(),
        'showSuggestionHint': 'false',
      }),
      throwsA(isA<UnknownWireValueException>()),
    );
  });

  test('ein geänderter Schalter geht allein in den Body', () {
    final body = <String, dynamic>{'showSuggestionHint': false};
    expect(
      SyncPayloadCodec.serverPayload(
        _mutation(LocalMutationOperation.update, body),
        body,
        4,
      ),
      {
        'trainingRestSettingsId': _settingsId,
        'baseVersion': 4,
        'showSuggestionHint': false,
      },
    );
  });

  test('ein ungültiger oder unvollständiger Snapshot verlangt ein Update', () {
    for (final snapshot in [
      _snapshot(warmup: 4),
      _snapshot(normal: 1801),
      _snapshot(normal: null),
      _snapshot(warmup: '90'),
      _snapshot(warmup: 90.5),
    ]) {
      expect(
        () => SyncPayloadCodec.normalizeSnapshot(
          'TrainingRestSettings',
          snapshot,
        ),
        throwsA(isA<UnknownWireValueException>()),
        reason: '$snapshot',
      );
    }
  });
}
