import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/local/local_mutation.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_payload_codec.dart';
import 'package:gainer_mobile/data/repositories/sync/three_way_merge.dart';
import 'package:gainer_mobile/domain/models/training/training_plan_model.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';

// Cardio-Blöcke im Sync: Codec (Feld nur senden, wenn der Body es kennt, wie
// bei `mobilityEntries`) und Dreiwege-Merge (die Liste ist ein Wert).

const _planId = 'dddddddd-dddd-4ddd-8ddd-dddddddddddd';
const _workoutId = '22222222-2222-4222-8222-222222222222';

Map<String, Object?> _block(
  String id, {
  int minutes = 5,
  String activity = 'Elliptical',
  String? intensity,
}) => {
  'cardioBlockId': id,
  'placement': 'before',
  'kind': 'warmup',
  'activityType': activity,
  'targetMinutes': minutes,
  'intensity': intensity,
};

/// Plan wie die App ihn schreibt; [cardio] null lässt das Feld weg wie in
/// Bodies einer älteren App-Version.
Map<String, Object?> _plan({
  List<Map<String, Object?>>? cardio,
  String name = 'Push A',
}) => {
  'planId': _planId,
  'name': name,
  'notes': null,
  'previousValueSource': 'plan',
  'entries': [
    {
      'entryId': 'ffffffff-ffff-4fff-8fff-fffffffffff1',
      'exerciseId': 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
      'warmupSets': 1,
      'workingSets': 3,
      'notes': null,
      'supersetId': null,
    },
  ],
  'sortOrder': 0,
  'isArchived': false,
  'cardioBlocks': ?cardio,
};

Map<String, Object?> _workout({
  List<Map<String, Object?>>? cardio,
  String title = 'Push',
}) => {
  'workoutId': _workoutId,
  'title': title,
  'notes': null,
  'startedAtUtc': '2026-12-09T17:00:00.000Z',
  'endedAtUtc': null,
  'previousValueSource': 'exercise',
  'sourcePlanId': _planId,
  'sourceWorkoutId': null,
  'exercises': <Object?>[],
  'cardioBlocks': ?cardio,
  'deletedAtUtc': null,
};

LocalMutation _mutation(String type, String id, Object? body) => LocalMutation(
  mutationId: '33333333-3333-4333-8333-333333333333',
  accountId: '11111111-1111-4111-8111-111111111111',
  aggregateType: type,
  aggregateId: id,
  sequence: 1,
  status: LocalMutationStatus.pending,
  createdAtUtc: DateTime.utc(2026, 12, 9),
  operation: LocalMutationOperation.update,
  baseVersion: 3,
  body: body,
);

Map<String, dynamic> _sentPlan(Map<String, Object?> body) =>
    (SyncPayloadCodec.serverPayload(
          _mutation('training-plan', _planId, body),
          body,
          3,
        ) as Map<String, dynamic>)['plan']
        as Map<String, dynamic>;

Map<String, dynamic> _sentWorkout(Map<String, Object?> body) =>
    (SyncPayloadCodec.serverPayload(
          _mutation('workout', _workoutId, body),
          body,
          3,
        ) as Map<String, dynamic>)['workout']
        as Map<String, dynamic>;

void main() {
  group('Codec', () {
    test('Plan sendet die Blöcke in ihrer Reihenfolge', () {
      final sent = _sentPlan(
        _plan(
          cardio: [
            _block('b', intensity: 'locker'),
            _block('a'),
          ],
        ),
      );

      expect(sent['cardioBlocks'], [
        _block('b', intensity: 'locker'),
        _block('a'),
      ]);
    });

    test('leere Liste löscht, fehlendes Feld lässt die Blöcke', () {
      expect(_sentPlan(_plan(cardio: const []))['cardioBlocks'], []);
      expect(_sentPlan(_plan()).containsKey('cardioBlocks'), isFalse);
    });

    test('das Planmodell schreibt das Feld immer', () {
      final body = TrainingPlanModel.fromJson(_plan()).toJson();

      expect(_sentPlan(body)['cardioBlocks'], []);
    });

    test('Training sendet den Haken mit', () {
      final sent = _sentWorkout(
        _workout(
          cardio: [
            {..._block('a'), 'completed': true},
          ],
        ),
      );

      expect(sent['cardioBlocks'], [
        {..._block('a'), 'completed': true},
      ]);
      expect(_sentWorkout(_workout()).containsKey('cardioBlocks'), isFalse);
    });

    test('Ziel: „keins“ geht ausdrücklich, ohne Feld bleibt es', () {
      Map<String, dynamic> sent(Map<String, Object?> block) =>
          ((_sentPlan(_plan(cardio: [block]))['cardioBlocks'] as List).single
              as Map<String, dynamic>);
      const zone = {'type': 'zone', 'zone': 2};

      expect(sent({..._block('a'), 'target': zone})['target'], zone);
      expect(sent({..._block('a'), 'target': null})['target'], {
        'type': 'none',
      });
      // Body einer älteren App-Version.
      expect(sent(_block('a')).containsKey('target'), isFalse);
    });

    test('Training sendet den Planblock nur, wenn er bekannt ist', () {
      Map<String, dynamic> sent(Object? planBlockId) =>
          (_sentWorkout(
                        _workout(
                          cardio: [
                            {
                              ..._block('a'),
                              'completed': false,
                              'planCardioBlockId': planBlockId,
                            },
                          ],
                        ),
                      )['cardioBlocks']
                      as List)
                  .single
              as Map<String, dynamic>;

      expect(sent('p')['planCardioBlockId'], 'p');
      expect(sent(null).containsKey('planCardioBlockId'), isFalse);
    });

    test('Snapshots mit und ohne Blöcke bestehen die Prüfung', () {
      SyncPayloadCodec.verifyTrainingSnapshot(
        'TrainingPlan',
        _plan(cardio: [_block('a')]),
      );
      SyncPayloadCodec.verifyTrainingSnapshot('TrainingPlan', _plan());
      SyncPayloadCodec.verifyTrainingSnapshot(
        'Workout',
        _workout(
          cardio: [
            {..._block('a'), 'completed': false},
          ],
        ),
      );
      expect(
        Workout.fromJson(
          _workout(
            cardio: [
              {..._block('a'), 'completed': true},
            ],
          ),
        ).cardioBlocks.single.completed,
        isTrue,
      );
    });
  });

  group('Dreiwege-Merge', () {
    Map<String, Object?>? mergePlans(
      Map<String, Object?> base,
      Map<String, Object?> ours,
      Map<String, Object?> theirs,
    ) => threeWayMerge(
      base: base,
      ours: ours,
      theirs: theirs,
      aggregateType: 'training-plan',
    );

    test('fremd hinzugefügte Blöcke und eigener Name gehen zusammen', () {
      final merged = mergePlans(
        _plan(cardio: const []),
        _plan(cardio: const [], name: 'Push B'),
        _plan(cardio: [_block('a')]),
      );

      // Das Modell schreibt „kein Ziel“ ausdrücklich.
      expect(merged!['cardioBlocks'], [
        {..._block('a'), 'target': null},
      ]);
      expect(merged['name'], 'Push B');
    });

    test('Basis und eigener Stand ohne Feld übernehmen fremde Blöcke', () {
      // Älterer lokaler Stand vor dem Update, der Assistent hat Blöcke gesetzt.
      final merged = mergePlans(
        _plan(),
        _plan(name: 'Push B'),
        _plan(cardio: [_block('a')]),
      );

      // Das Modell schreibt „kein Ziel“ ausdrücklich.
      expect(merged!['cardioBlocks'], [
        {..._block('a'), 'target': null},
      ]);
      expect(merged['name'], 'Push B');
    });

    test('eigener Stand einer älteren App-Version behält das Ziel', () {
      const zone = {'type': 'zone', 'zone': 2};
      final merged = mergePlans(
        _plan(
          cardio: [
            {..._block('a'), 'target': zone},
          ],
        ),
        _plan(cardio: [_block('a', minutes: 10)]),
        _plan(
          name: 'Push B',
          cardio: [
            {..._block('a'), 'target': zone},
          ],
        ),
      );

      expect(merged!['cardioBlocks'], [
        {..._block('a', minutes: 10), 'target': zone},
      ]);
      expect(merged['name'], 'Push B');
    });

    test('nur eine Seite nennt „kein Ziel“: keine fremde Änderung', () {
      final merged = mergePlans(
        _plan(cardio: [_block('a')]),
        _plan(cardio: [_block('a', minutes: 10)]),
        _plan(
          name: 'Push B',
          cardio: [
            {..._block('a'), 'target': null},
          ],
        ),
      );

      expect(merged!['cardioBlocks'], [
        {..._block('a', minutes: 10), 'target': null},
      ]);
      expect(merged['name'], 'Push B');
    });

    test('beide Seiten ändern die Blöcke verschieden: Konflikt', () {
      expect(
        mergePlans(
          _plan(cardio: [_block('a')]),
          _plan(cardio: [_block('a', minutes: 10)]),
          _plan(cardio: [_block('a'), _block('b')]),
        ),
        isNull,
      );
    });

    test('ungültige Zieldauer im Ergebnis ist ein Konflikt', () {
      expect(
        mergePlans(
          _plan(cardio: const []),
          _plan(cardio: [_block('a', minutes: 0)]),
          _plan(cardio: const [], name: 'Push B'),
        ),
        isNull,
      );
    });

    test('Training: neu gespeicherter Stand einer älteren App-Version behält '
        'Ziel und Planblock', () {
      const zone = {'type': 'zone', 'zone': 2};
      final stored = {
        ..._block('a'),
        'completed': false,
        'target': zone,
        'planCardioBlockId': 'p',
      };
      final merged = threeWayMerge(
        base: _workout(cardio: [stored]),
        // Die neue App hat den alten Stand gelesen und erneut gespeichert.
        ours: Workout.fromJson(
          _workout(
            cardio: [
              {..._block('a'), 'completed': true},
            ],
          ),
        ).toJson(),
        theirs: _workout(cardio: [stored], title: 'Push am Abend'),
        aggregateType: 'workout',
      );

      expect(merged!['cardioBlocks'], [
        {...stored, 'completed': true},
      ]);
      expect(merged['title'], 'Push am Abend');
    });

    test('Training: eigener Haken bleibt bei fremdem Titel', () {
      final merged = threeWayMerge(
        base: _workout(
          cardio: [
            {..._block('a'), 'completed': false},
          ],
        ),
        ours: _workout(
          cardio: [
            {..._block('a'), 'completed': true},
          ],
        ),
        theirs: _workout(
          cardio: [
            {..._block('a'), 'completed': false},
          ],
          title: 'Push am Abend',
        ),
        aggregateType: 'workout',
      );

      expect(merged!['cardioBlocks'], [
        {..._block('a'), 'completed': true, 'target': null},
      ]);
      expect(merged['title'], 'Push am Abend');
    });
  });
}
