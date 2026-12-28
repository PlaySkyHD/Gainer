import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/local/local_mutation.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_payload_codec.dart';
import 'package:gainer_mobile/data/repositories/sync/three_way_merge.dart';
import 'package:gainer_mobile/domain/models/training/training_plan_model.dart';

// Wiederholungsziel eines Planeintrags im Sync (#1349): „kein Ziel“ geht
// ausdrücklich, ein Stand einer älteren App-Version ohne Feld behält das
// gespeicherte Ziel.

const _planId = 'dddddddd-dddd-4ddd-8ddd-dddddddddddd';
const _range = {'type': 'range', 'low': 8, 'high': 10};

/// Eintrag wie die neue App ihn schreibt; [_old] ohne Feld.
Map<String, Object?> _entry(Object? target, {int sets = 3}) => {
  ..._old(sets: sets),
  'repetitionTarget': target,
};

Map<String, Object?> _old({int sets = 3}) => {
  'entryId': 'ffffffff-ffff-4fff-8fff-fffffffffff1',
  'exerciseId': 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
  'warmupSets': 1,
  'workingSets': sets,
  'notes': null,
  'supersetId': null,
};

Map<String, Object?> _plan(
  Map<String, Object?> entry, {
  String name = 'Push A',
}) => {
  'planId': _planId,
  'name': name,
  'notes': null,
  'previousValueSource': 'plan',
  'entries': [entry],
  'sortOrder': 0,
  'isArchived': false,
  'cardioBlocks': const <Object?>[],
};

Map<String, dynamic> _sent(Map<String, Object?> entry) {
  final body = _plan(entry);
  final payload = SyncPayloadCodec.serverPayload(
    LocalMutation(
      mutationId: '33333333-3333-4333-8333-333333333333',
      accountId: '11111111-1111-4111-8111-111111111111',
      aggregateType: 'training-plan',
      aggregateId: _planId,
      sequence: 1,
      status: LocalMutationStatus.pending,
      createdAtUtc: DateTime.utc(2026, 12, 28),
      operation: LocalMutationOperation.update,
      baseVersion: 3,
      body: body,
    ),
    body,
    3,
  ) as Map<String, dynamic>;
  final plan = payload['plan'] as Map<String, dynamic>;
  return (plan['entries'] as List).single as Map<String, dynamic>;
}

/// Eintrag nach dem Zusammenführen; `null` bei einem Konflikt.
Map<String, Object?>? _merge(
  Map<String, Object?> base,
  Map<String, Object?> ours,
  Map<String, Object?> theirs,
) {
  final merged = threeWayMerge(
    base: _plan(base),
    ours: _plan(ours),
    theirs: _plan(theirs, name: 'Push B'),
    aggregateType: 'training-plan',
  );
  if (merged == null) return null;
  expect(merged['name'], 'Push B');
  return (merged['entries']! as List).single as Map<String, Object?>;
}

void main() {
  test('Codec: Bereich, „keins“ und fehlendes Feld', () {
    expect(_sent(_entry(_range))['repetitionTarget'], _range);
    expect(_sent(_entry(null))['repetitionTarget'], {'type': 'none'});
    expect(_sent(_old()).containsKey('repetitionTarget'), isFalse);
  });

  test('Modell: Ziel, „kein Ziel“ und ein Stand ohne Angabe', () {
    final set = PlanEntry.fromJson(_entry(_range));
    expect(set.repetitionTarget, (low: 8, high: 10));
    expect(set.toJson(), _entry(_range));
    expect(PlanEntry.fromJson(_entry(null)).toJson(), _entry(null));

    final old = PlanEntry.fromJson(_old());
    expect(old.toJson(), _old());
    // Eine andere Änderung nennt das Ziel weiterhin nicht, ein gesetztes schon.
    expect(old.copyWith(workingSets: 4).toJson(), _old(sets: 4));
    expect(
      old.copyWith(repetitionTarget: () => (low: 8, high: 10)).toJson(),
      _entry(_range),
    );
    expect(set.copyWith(repetitionTarget: () => null).toJson(), _entry(null));
    // Eine Zielart einer neueren Version überschreibt die App nicht.
    expect(PlanEntry.fromJson(_entry({'type': 'amrap'})).toJson(), _old());
  });

  test('Modell: gleich nur mit gleichem Ziel', () {
    final entry = PlanEntry.fromJson(_entry(_range));
    expect(entry, PlanEntry.fromJson(_entry(_range)));
    expect(entry, isNot(PlanEntry.fromJson(_entry(null))));
  });

  test('Merge: Ziel der einen und Satzzahl der anderen Seite gehen '
      'zusammen', () {
    expect(
      _merge(_entry(null), _entry(null, sets: 4), _entry(_range)),
      _entry(_range, sets: 4),
    );
    expect(
      _merge(_entry(null), _entry(_range), _entry(null, sets: 4)),
      _entry(_range, sets: 4),
    );
    // Basis und eigener Stand von vor dem Update.
    expect(_merge(_old(), _old(), _entry(_range)), _entry(_range));
  });

  test('Merge: eigener Stand ohne Feld behält das Ziel', () {
    expect(
      _merge(
        _entry(_range),
        // Vom neuen Modell gelesen und wieder geschrieben.
        PlanEntry.fromJson(_old(sets: 4)).toJson(),
        _entry(_range),
      ),
      _entry(_range, sets: 4),
    );
    expect(_merge(_old(), _old(sets: 4), _entry(null)), _entry(null, sets: 4));
  });

  test('Merge: eigenes Entfernen gilt, verschiedene Ziele sind ein '
      'Konflikt', () {
    expect(_merge(_entry(_range), _entry(null), _entry(_range)), _entry(null));
    expect(
      _merge(
        _entry(null),
        _entry(_range),
        _entry({'type': 'range', 'low': 5, 'high': 7}),
      ),
      isNull,
    );
    // „Von“ und „Bis“ sind ein Wert: Aus 8–12 und 6–10 wird nie 6–12.
    expect(
      _merge(
        _entry(_range),
        _entry({'type': 'range', 'low': 8, 'high': 12}),
        _entry({'type': 'range', 'low': 6, 'high': 10}),
      ),
      isNull,
    );
  });
}
