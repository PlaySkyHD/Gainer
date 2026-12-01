import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/local/local_mutation.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_payload_codec.dart';
import 'package:gainer_mobile/data/repositories/sync/three_way_merge.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';

// Block „Dehnen & Mobilität“ im Sync: Codec (Feld nur senden, wenn der Body es
// kennt) und Dreiwege-Merge (die Liste ist ein Wert).

const _workoutId = '22222222-2222-4222-8222-222222222222';

Map<String, Object?> _entry(
  String id, {
  int seconds = 30,
  bool perSide = false,
}) => {
  'mobilityEntryId': id,
  'mobilityExerciseId': 'mob-$id',
  'durationSeconds': seconds,
  'perSide': perSide,
};

/// Training wie die App es schreibt; [mobility] null lässt das Feld weg wie
/// in Bodies einer älteren App-Version.
Map<String, Object?> _body({List<Map<String, Object?>>? mobility}) => {
  'workoutId': _workoutId,
  'title': 'Push',
  'notes': null,
  'startedAtUtc': '2026-11-29T17:00:00.000Z',
  'endedAtUtc': '2026-11-29T18:10:00.000Z',
  'previousValueSource': 'exercise',
  'sourcePlanId': null,
  'sourceWorkoutId': null,
  'exercises': <Object?>[],
  'mobilityEntries': ?mobility,
  'deletedAtUtc': null,
};

/// Serverstand: Zeiten ohne Millisekunden und mit Zeitstempeln.
Map<String, Object?> _server({
  List<Map<String, Object?>> mobility = const [],
  String title = 'Push',
}) => {
  ..._body(mobility: mobility),
  'title': title,
  'startedAtUtc': '2026-11-29T17:00:00Z',
  'endedAtUtc': '2026-11-29T18:10:00Z',
  'createdAtUtc': '2026-11-29T18:10:00Z',
  'updatedAtUtc': '2026-11-30T08:00:00Z',
};

LocalMutation _mutation(Object? body) => LocalMutation(
  mutationId: '33333333-3333-4333-8333-333333333333',
  accountId: '11111111-1111-4111-8111-111111111111',
  aggregateType: 'workout',
  aggregateId: _workoutId,
  sequence: 1,
  status: LocalMutationStatus.pending,
  createdAtUtc: DateTime.utc(2026, 11, 29),
  operation: LocalMutationOperation.update,
  baseVersion: 3,
  body: body,
);

Map<String, dynamic> _sentWorkout(Map<String, Object?> body) {
  final payload = SyncPayloadCodec.serverPayload(
    _mutation(body),
    body,
    3,
  ) as Map<String, dynamic>;
  return payload['workout'] as Map<String, dynamic>;
}

Map<String, Object?>? _merge(
  Map<String, Object?> base,
  Map<String, Object?> ours,
  Map<String, Object?> theirs,
) => threeWayMerge(
  base: base,
  ours: ours,
  theirs: theirs,
  aggregateType: 'workout',
);

void main() {
  group('Codec', () {
    test('sendet die Einträge in ihrer Reihenfolge', () {
      final sent = _sentWorkout(
        _body(mobility: [_entry('b', perSide: true), _entry('a', seconds: 45)]),
      );

      expect(sent['mobilityEntries'], [
        _entry('b', perSide: true),
        _entry('a', seconds: 45),
      ]);
    });

    test('sendet eine leere Liste, damit der Server löscht', () {
      expect(_sentWorkout(_body(mobility: const []))['mobilityEntries'], []);
    });

    test('Body einer älteren App ohne Feld sendet kein Feld', () {
      expect(_sentWorkout(_body()).containsKey('mobilityEntries'), isFalse);
    });

    test('das Modell schreibt das Feld immer', () {
      final body = Workout.fromJson(_body()).toJson();

      expect(_sentWorkout(body)['mobilityEntries'], []);
    });

    test('Snapshot mit und ohne Einträge besteht die Prüfung', () {
      for (final snapshot in [
        _server(mobility: [_entry('a', perSide: true)]),
        {..._server()}..remove('mobilityEntries'),
      ]) {
        final normalized = SyncPayloadCodec.normalizeSnapshot('Workout', {
          ...snapshot,
          'version': 4,
        });
        SyncPayloadCodec.verifyTrainingSnapshot('Workout', normalized);
      }
      final normalized =
          SyncPayloadCodec.normalizeSnapshot('Workout', {
                ..._server(mobility: [_entry('a', perSide: true)]),
                'version': 4,
              })!
              as Map<String, dynamic>;
      expect(
        Workout.fromJson(normalized).mobilityEntries.single.perSide,
        isTrue,
      );
    });
  });

  group('Dreiwege-Merge', () {
    test('Dauer lokal und neuer Eintrag fremd geändert: Konflikt', () {
      final base = _server(mobility: [_entry('a')]);

      expect(
        _merge(
          base,
          _body(mobility: [_entry('a', seconds: 45)]),
          _server(mobility: [_entry('a'), _entry('b')]),
        ),
        isNull,
      );
    });

    test('nur fremd geändert: fremde Liste gilt', () {
      final merged = _merge(
        _server(mobility: [_entry('a')]),
        _body(mobility: [_entry('a')]),
        _server(mobility: [_entry('a'), _entry('b')], title: 'Push am Abend'),
      );

      expect(merged!['mobilityEntries'], [_entry('a'), _entry('b')]);
      expect(merged['title'], 'Push am Abend');
    });

    test('nur lokal geändert, fremd der Titel: eigene Liste bleibt', () {
      final merged = _merge(
        _server(mobility: [_entry('a')]),
        _body(mobility: [_entry('a', seconds: 60)]),
        _server(mobility: [_entry('a')], title: 'Push am Abend'),
      );

      expect(merged!['mobilityEntries'], [_entry('a', seconds: 60)]);
      expect(merged['title'], 'Push am Abend');
    });

    test('beide Seiten gleich geändert: kein Konflikt', () {
      final merged = _merge(
        _server(),
        _body(mobility: [_entry('a')]),
        _server(mobility: [_entry('a')]),
      );

      expect(merged!['mobilityEntries'], [_entry('a')]);
    });

    test('Basis ohne Feld gilt als leere Liste', () {
      final base = {..._server()}..remove('mobilityEntries');
      final merged = _merge(
        base,
        _body(mobility: [_entry('a')]),
        _server(title: 'Push am Abend'),
      );

      expect(merged!['mobilityEntries'], [_entry('a')]);
    });

    test('ungültige Dauer im Ergebnis ist ein Konflikt', () {
      expect(
        _merge(
          _server(),
          _body(mobility: [_entry('a', seconds: 3)]),
          _server(title: 'Push am Abend'),
        ),
        isNull,
      );
    });
  });
}
