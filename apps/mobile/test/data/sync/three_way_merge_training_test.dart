import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/sync/three_way_merge.dart';

// Drei-Wege-Merge der Trainingstypen (Sync-Protokoll 7). Die Basis und der
// fremde Stand haben die Form des Server-Snapshots (ohne `version`), der
// eigene Stand die Form, die die App schreibt.

Map<String, Object?> _planEntry(
  String id, {
  String exercise = 'ex-bench',
  int warmupSets = 0,
  int workingSets = 3,
  String? notes,
  String? supersetId,
}) => {
  'entryId': id,
  'exerciseId': exercise,
  'warmupSets': warmupSets,
  'workingSets': workingSets,
  'notes': notes,
  'supersetId': supersetId,
};

/// Plan wie im Serverstand oder, mit [server] `false`, wie die App ihn
/// schreibt (ohne Zeitstempel).
Map<String, Object?> _plan(
  List<Map<String, Object?>> entries, {
  String name = 'Push',
  String? notes,
  bool archived = false,
  int sortOrder = 0,
  bool server = true,
}) => {
  'planId': 'plan-1',
  'name': name,
  'notes': notes,
  'previousValueSource': 'exercise',
  'entries': entries,
  'sortOrder': sortOrder,
  'isArchived': archived,
  if (server) 'createdAtUtc': '2026-11-30T06:00:00Z',
  if (server) 'updatedAtUtc': '2026-11-30T08:00:00Z',
};

Map<String, Object?>? _mergePlans(
  Map<String, Object?> base,
  Map<String, Object?> ours,
  Map<String, Object?> theirs,
) => threeWayMerge(
  base: base,
  ours: ours,
  theirs: theirs,
  aggregateType: 'training-plan',
);

Map<String, Object?> _set(
  String id, {
  num? weightKg = 80,
  int? repetitions = 8,
  String setType = 'normal',
}) => {
  'setId': id,
  'setType': setType,
  'weightKg': weightKg,
  'repetitions': repetitions,
  'rir': null,
  'notes': null,
};

Map<String, Object?> _block(
  String id,
  List<Map<String, Object?>> sets, {
  String name = 'Bankdrücken',
  String? notes,
}) => {
  'workoutExerciseId': id,
  'sourceExerciseId': 'ex-$id',
  'exerciseNameSnapshot': name,
  'exerciseTypeSnapshot': 'strength',
  'notes': notes,
  'supersetId': null,
  'sets': sets,
};

/// Beendetes Training; der Server schreibt Zeiten ohne Millisekunden, die
/// App mit.
Map<String, Object?> _workout(
  List<Map<String, Object?>> exercises, {
  String title = 'Push',
  String? notes,
  bool server = true,
}) => {
  'workoutId': 'workout-1',
  'title': title,
  'notes': notes,
  'startedAtUtc': server ? '2026-11-29T17:00:00Z' : '2026-11-29T17:00:00.000Z',
  'endedAtUtc': server ? '2026-11-29T18:10:00Z' : '2026-11-29T18:10:00.000Z',
  'previousValueSource': 'exercise',
  'sourcePlanId': null,
  'sourceWorkoutId': null,
  'exercises': exercises,
  'deletedAtUtc': null,
  if (server) 'createdAtUtc': '2026-11-29T18:10:00Z',
  if (server) 'updatedAtUtc': '2026-11-30T08:00:00Z',
};

Map<String, Object?>? _mergeWorkouts(
  Map<String, Object?> base,
  Map<String, Object?> ours,
  Map<String, Object?> theirs,
) => threeWayMerge(
  base: base,
  ours: ours,
  theirs: theirs,
  aggregateType: 'workout',
);

Map<String, Object?> _schedule({
  List<String?> slots = const ['plan-1', null],
  List<Map<String, Object?>> shifts = const [],
  List<Map<String, Object?>> exceptions = const [],
  String anchorDate = '2026-11-30',
  String validFrom = '2026-11-30',
  List<Map<String, Object?>> breaks = const [],
}) => {
  'scheduleId': 'schedule-1',
  'mode': 'cycle',
  'anchorDate': anchorDate,
  'validFrom': validFrom,
  'slots': [
    for (final slot in slots) {'planId': slot},
  ],
  'shifts': shifts,
  'exceptions': exceptions,
  'breaks': breaks,
  'updatedAtUtc': '2026-11-30T08:00:00Z',
};

Map<String, Object?> _exercise({
  String name = 'Kabelzug',
  List<String> primary = const [],
  String? equipment,
  bool archived = false,
}) => {
  'id': 'ex-1',
  'name': name,
  'exerciseType': 'strength',
  'description': null,
  'targetMuscle': null,
  'muscleGroup': null,
  'equipment': equipment,
  'notes': null,
  'bodyweightFactor': null,
  'weightFactor': null,
  'primaryMuscles': primary,
  'secondaryMuscles': const <String>[],
  'isBase': false,
  'isArchived': archived,
};

List<String> _entryIds(Map<String, Object?>? plan) => [
  for (final entry in plan!['entries']! as List) (entry as Map)['entryId'],
];

void main() {
  test('Trainingstypen führen ab Protokoll 7 zusammen, Cardio nicht', () {
    for (final type in [
      'training-plan',
      'training-schedule',
      'workout',
      'custom-exercise',
    ]) {
      expect(supportsThreeWayMerge(type), isTrue, reason: type);
    }
    expect(supportsThreeWayMerge('cardio-session'), isFalse);
  });

  group('Trainingsplan', () {
    test('fremder neuer Eintrag und eigener Name gehen zusammen', () {
      final base = _plan([_planEntry('a'), _planEntry('b')]);
      final merged = _mergePlans(
        base,
        _plan(
          [_planEntry('a'), _planEntry('b')],
          name: 'Push A',
          server: false,
        ),
        _plan([
          _planEntry('a'),
          _planEntry('c', exercise: 'ex-fly', workingSets: 2),
          _planEntry('b'),
        ]),
      );

      expect(merged!['name'], 'Push A');
      expect(_entryIds(merged), ['a', 'c', 'b']);
    });

    test('verschiedene Einträge auf beiden Seiten geändert', () {
      final base = _plan([_planEntry('a'), _planEntry('b')]);
      final merged = _mergePlans(
        base,
        _plan([
          _planEntry('a', workingSets: 5),
          _planEntry('b'),
        ], server: false),
        _plan([_planEntry('a'), _planEntry('b', notes: 'Langsam')]),
      );

      final entries = merged!['entries']! as List;
      expect((entries[0] as Map)['workingSets'], 5);
      expect((entries[1] as Map)['notes'], 'Langsam');
    });

    test('derselbe Eintrag verschieden geändert ist ein Konflikt', () {
      final base = _plan([_planEntry('a')]);

      expect(
        _mergePlans(
          base,
          _plan([_planEntry('a', workingSets: 4)], server: false),
          _plan([_planEntry('a', workingSets: 5)]),
        ),
        isNull,
      );
    });

    test('eigene Änderung bleibt zu senden', () {
      final theirs = _plan([_planEntry('a')], sortOrder: 3);
      final merged = _mergePlans(
        _plan([_planEntry('a')]),
        _plan([_planEntry('a')], name: 'Push A', server: false),
        theirs,
      );

      expect(
        matchesForeignState(
          merged: merged,
          theirs: theirs,
          aggregateType: 'training-plan',
        ),
        isFalse,
      );
    });

    test('fremde Sortierung übernimmt der eigene Stand', () {
      final base = _plan([_planEntry('a')]);
      final merged = _mergePlans(
        base,
        _plan([_planEntry('a', notes: 'Pause 2 min')], server: false),
        _plan([_planEntry('a')], sortOrder: 3),
      );

      expect(merged!['sortOrder'], 3);
      expect(
        ((merged['entries']! as List).single as Map)['notes'],
        'Pause 2 min',
      );
    });

    test('fremd archiviert bei eigener Änderung ist ein Konflikt', () {
      final base = _plan([_planEntry('a')]);

      expect(
        _mergePlans(
          base,
          _plan([_planEntry('a')], name: 'Push neu', server: false),
          _plan([_planEntry('a')], archived: true),
        ),
        isNull,
      );
    });

    test('eigenes Archivieren behält die fremde Änderung', () {
      final base = _plan([_planEntry('a')]);
      final merged = _mergePlans(
        base,
        _plan([_planEntry('a')], archived: true, server: false),
        _plan([_planEntry('a')], notes: 'Neu'),
      );

      expect(merged!['isArchived'], isTrue);
      expect(merged['notes'], 'Neu');
    });

    test('beide Seiten archiviert: kein Konflikt, nichts zu senden', () {
      final base = _plan([_planEntry('a')]);
      final theirs = _plan([_planEntry('a')], archived: true, sortOrder: 2);
      final merged = _mergePlans(
        base,
        _plan([_planEntry('a')], archived: true, server: false),
        theirs,
      );

      expect(merged!['isArchived'], isTrue);
      expect(
        matchesForeignState(
          merged: merged,
          theirs: theirs,
          aggregateType: 'training-plan',
        ),
        isTrue,
      );
    });

    test('mehr als 50 Einträge sind ein Konflikt', () {
      final full = [for (var i = 0; i < 50; i++) _planEntry('e$i')];

      expect(
        _mergePlans(
          _plan(full),
          _plan([...full, _planEntry('o')], server: false),
          _plan([...full, _planEntry('t')]),
        ),
        isNull,
      );
    });
  });

  group('Training', () {
    test('fremd neu geschätzte Energie geht mit eigenem Titel zusammen', () {
      Map<String, Object?> withEnergy(
        Map<String, Object?> workout,
        num? kcal,
        String? method,
      ) => {
        ...workout,
        'energyKcal': kcal,
        'energyMethod': method,
        'energyAlgorithm': method == null ? null : 'unit-energy-v1',
      };
      final blocks = [
        _block('x', [_set('x1')]),
      ];
      final merged = _mergeWorkouts(
        withEnergy(_workout(blocks), 200, 'met'),
        withEnergy(
          _workout(blocks, title: 'Push spät', server: false),
          200,
          'met',
        ),
        withEnergy(_workout(blocks), 230, 'met'),
      );

      expect(merged!['title'], 'Push spät');
      expect(merged['energyKcal'], 230);
      expect(merged['energyMethod'], 'met');

      // Eigene Eingabe von Hand gegen fremde Neuschätzung: Konflikt.
      expect(
        _mergeWorkouts(
          withEnergy(_workout(blocks), 200, 'met'),
          withEnergy(_workout(blocks, server: false), 300, 'manual'),
          withEnergy(_workout(blocks), 230, 'met'),
        ),
        isNull,
      );
    });

    test('Sätze verschiedener Übungen gehen zusammen', () {
      final base = _workout([
        _block('x', [_set('x1')]),
        _block('y', [_set('y1')], name: 'Rudern'),
      ]);
      final merged = _mergeWorkouts(
        base,
        _workout([
          _block('x', [_set('x1')]),
          _block('y', [_set('y1'), _set('y2')], name: 'Rudern'),
        ], server: false),
        _workout([
          _block('x', [_set('x1', weightKg: 82.5)]),
          _block('y', [_set('y1')], name: 'Rudern'),
        ], title: 'Push am Abend'),
      );

      final exercises = merged!['exercises']! as List;
      expect(merged['title'], 'Push am Abend');
      expect(merged['startedAtUtc'], '2026-11-29T17:00:00.000Z');
      expect(
        (((exercises[0] as Map)['sets'] as List).single as Map)['weightKg'],
        82.5,
      );
      expect(((exercises[1] as Map)['sets'] as List).length, 2);
    });

    test('Dauer und Strecke der App überstehen eine fremde Änderung', () {
      Map<String, Object?> carry(int? meters, int? seconds) => {
        ..._set('x1', weightKg: 32, repetitions: null),
        'durationSeconds': seconds,
        'distanceMeters': meters,
      };
      Map<String, Object?> block(Map<String, Object?> set) => {
        ..._block('x', [set], name: 'Farmer’s Walk'),
        'exerciseTypeSnapshot': 'carry',
      };
      final merged = _mergeWorkouts(
        _workout([block(carry(30, null))]),
        _workout([block(carry(40, 45))], server: false),
        _workout([block(carry(30, null))], title: 'Tragen'),
      );

      expect(merged!['title'], 'Tragen');
      final set =
          (((merged['exercises']! as List).single as Map)['sets'] as List)
                  .single
              as Map;
      expect((set['distanceMeters'], set['durationSeconds']), (40, 45));
      // Beide Seiten ändern den Satz: sichtbarer Konflikt statt Verlust.
      expect(
        _mergeWorkouts(
          _workout([block(carry(30, null))]),
          _workout([block(carry(40, null))], server: false),
          _workout([block(carry(30, 60))]),
        ),
        isNull,
      );
    });

    test('ein Stand ohne Dauer und Strecke gilt nicht als geändert', () {
      final merged = _mergeWorkouts(
        _workout([
          _block('x', [_set('x1')]),
        ]),
        _workout([
          _block('x', [
            {..._set('x1'), 'durationSeconds': null, 'distanceMeters': null},
          ]),
        ], server: false),
        _workout([
          _block('x', [_set('x1', weightKg: 85)]),
        ]),
      );

      final block = (merged!['exercises']! as List).single as Map;
      expect(((block['sets'] as List).single as Map)['weightKg'], 85);
    });

    test('Sätze derselben Übung auf beiden Seiten geändert: Konflikt', () {
      final base = _workout([
        _block('x', [_set('x1'), _set('x2')]),
      ]);

      expect(
        _mergeWorkouts(
          base,
          _workout([
            _block('x', [_set('x1', repetitions: 10), _set('x2')]),
          ], server: false),
          _workout([
            _block('x', [_set('x1'), _set('x2', weightKg: 85)]),
          ]),
        ),
        isNull,
      );
    });

    test('Notiz einer Übung und neue fremde Übung gehen zusammen', () {
      final base = _workout([
        _block('x', [_set('x1')]),
      ]);
      final merged = _mergeWorkouts(
        base,
        _workout([
          _block('x', [_set('x1')], notes: 'Griff eng'),
        ], server: false),
        _workout([
          _block('x', [_set('x1')]),
          _block('z', [_set('z1')], name: 'Dips'),
        ]),
      );

      final exercises = merged!['exercises']! as List;
      expect((exercises[0] as Map)['notes'], 'Griff eng');
      expect((exercises[1] as Map)['exerciseNameSnapshot'], 'Dips');
    });
  });

  group('Rhythmus', () {
    const skip = {
      'date': '2026-12-02',
      'planId': 'plan-1',
      'movedToDate': null,
    };
    const move = {
      'date': '2026-12-02',
      'planId': 'plan-1',
      'movedToDate': '2026-12-03',
    };

    test('fremde Ausnahme und eigene Verschiebung gehen zusammen', () {
      const shift = {'fromDate': '2026-12-05', 'days': 2};
      final merged = threeWayMerge(
        base: _schedule(),
        ours: _schedule(shifts: [shift]),
        theirs: _schedule(exceptions: [skip]),
        aggregateType: 'training-schedule',
      );

      expect(merged!['shifts'], [shift]);
      expect(merged['exceptions'], [skip]);
    });

    test('Pause und neuer Rhythmus gehen zusammen, verschiedene Pausen '
        'nicht', () {
      const own = {'from': '2026-12-24', 'through': '2026-12-31'};
      Map<String, Object?>? merge(Map<String, Object?> theirs) => threeWayMerge(
        // Stand einer App vor den Pausen: Das Feld fehlt.
        base: {..._schedule()}..remove('breaks'),
        ours: _schedule(breaks: [own]),
        theirs: theirs,
        aggregateType: 'training-schedule',
      );

      final merged = merge(_schedule(slots: ['plan-2', null]))!;
      expect(merged['breaks'], [own]);
      expect((merged['slots']! as List).first, {'planId': 'plan-2'});
      expect(
        merge(
          _schedule(
            breaks: [
              {'from': '2026-12-24', 'through': '2027-01-03'},
            ],
          ),
        ),
        isNull,
      );
    });

    test('neuer Rhythmus gegen fremde Verschiebung ist ein Konflikt', () {
      const shift = {'fromDate': '2026-12-02', 'days': 1};

      expect(
        threeWayMerge(
          base: _schedule(),
          ours: _schedule(shifts: [shift]),
          theirs: _schedule(slots: ['plan-2', null, null]),
          aggregateType: 'training-schedule',
        ),
        isNull,
      );
    });

    test('fremder neuer Rhythmus gegen eigene Ausnahme ist ein Konflikt', () {
      expect(
        threeWayMerge(
          base: _schedule(),
          ours: _schedule(slots: ['plan-2', null]),
          theirs: _schedule(exceptions: [skip]),
          aggregateType: 'training-schedule',
        ),
        isNull,
      );
    });

    test('fremd gleiche Slots mit neuem Startslot gegen eigene Ausnahme: '
        'Konflikt', () {
      // save_training_schedule mit denselben Slots und startSlot 1 ab heute:
      // neuer Anker, Verschiebungen und Ausnahmen leer.
      expect(
        threeWayMerge(
          base: _schedule(),
          ours: _schedule(exceptions: [skip]),
          theirs: _schedule(anchorDate: '2026-11-29'),
          aggregateType: 'training-schedule',
        ),
        isNull,
      );
    });

    test('eigener neuer Start gegen fremde Verschiebung: Konflikt', () {
      expect(
        threeWayMerge(
          base: _schedule(),
          ours: _schedule(anchorDate: '2026-12-01', validFrom: '2026-12-01'),
          theirs: _schedule(
            shifts: [
              {'fromDate': '2026-12-02', 'days': 1},
            ],
          ),
          aggregateType: 'training-schedule',
        ),
        isNull,
      );
    });

    test('Ausnahmen auf beiden Seiten verschieden geändert: Konflikt', () {
      expect(
        threeWayMerge(
          base: _schedule(),
          ours: _schedule(exceptions: [move]),
          theirs: _schedule(exceptions: [skip]),
          aggregateType: 'training-schedule',
        ),
        isNull,
      );
    });
  });

  group('Reihenfolge', () {
    Map<String, Object?> sequence({
      List<String> slots = const ['plan-1', 'plan-2', 'plan-3'],
      String? next,
      String? setAt,
      int? goal,
    }) => {
      'scheduleId': 'schedule-1',
      'mode': 'sequence',
      'anchorDate': null,
      'validFrom': '2026-11-30',
      'slots': [
        for (final slot in slots) {'planId': slot},
      ],
      'shifts': const <Object?>[],
      'exceptions': const <Object?>[],
      'nextPlanId': next,
      'nextSetAtUtc': setAt,
      'weeklyGoal': goal,
      'updatedAtUtc': '2026-11-30T08:00:00Z',
    };
    Map<String, Object?>? merge(
      Map<String, Object?> base,
      Map<String, Object?> ours,
      Map<String, Object?> theirs,
    ) => threeWayMerge(
      base: base,
      ours: ours,
      theirs: theirs,
      aggregateType: 'training-schedule',
    );

    test('eigenes Überspringen und fremdes Wochenziel gehen zusammen', () {
      final merged = merge(
        sequence(),
        sequence(next: 'plan-3', setAt: '2026-12-01T08:00:00.000Z'),
        sequence(goal: 3),
      );
      expect(merged!['nextPlanId'], 'plan-3');
      expect(merged['nextSetAtUtc'], '2026-12-01T08:00:00.000Z');
      expect(merged['weeklyGoal'], 3);
    });

    test('beide Seiten legen verschieden fest: Konflikt', () {
      expect(
        merge(
          sequence(),
          sequence(next: 'plan-3', setAt: '2026-12-01T08:00:00.000Z'),
          sequence(next: 'plan-1', setAt: '2026-12-01T09:00:00.000Z'),
        ),
        isNull,
      );
    });

    test('gleicher Plan zu anderem Zeitpunkt ist ebenfalls ein Konflikt', () {
      expect(
        merge(
          sequence(),
          sequence(next: 'plan-3', setAt: '2026-12-01T08:00:00.000Z'),
          sequence(next: 'plan-3', setAt: '2026-12-01T09:00:00.000Z'),
        ),
        isNull,
      );
    });

    test('Wochenziel auf beiden Seiten verschieden: Konflikt', () {
      expect(merge(sequence(), sequence(goal: 2), sequence(goal: 4)), isNull);
    });

    test('fremder Moduswechsel gegen eigenes Festlegen: Konflikt', () {
      expect(
        merge(
          sequence(),
          sequence(next: 'plan-2', setAt: '2026-12-01T08:00:00.000Z'),
          _schedule(),
        ),
        isNull,
      );
    });

    test('fremd neue Reihenfolge gegen eigenes Festlegen: Konflikt', () {
      expect(
        merge(
          sequence(),
          sequence(next: 'plan-2', setAt: '2026-12-01T08:00:00.000Z'),
          sequence(slots: ['plan-3', 'plan-1', 'plan-2']),
        ),
        isNull,
      );
    });

    test('alter Stand ohne die neuen Felder führt zusammen', () {
      final base = sequence()
        ..remove('nextPlanId')
        ..remove('nextSetAtUtc')
        ..remove('weeklyGoal');
      final merged = merge(base, base, sequence(goal: 5));
      expect(merged!['weeklyGoal'], 5);
    });
  });

  group('Eigene Übung', () {
    test('fremde Muskeln und eigener Name gehen zusammen', () {
      final merged = threeWayMerge(
        base: _exercise(),
        ours: _exercise(name: 'Kabelzug eng'),
        theirs: _exercise(primary: ['chest']),
        aggregateType: 'custom-exercise',
      );

      expect(merged!['name'], 'Kabelzug eng');
      expect(merged['primaryMuscles'], ['chest']);
    });

    test('beide Seiten archiviert: kein Konflikt', () {
      final merged = threeWayMerge(
        base: _exercise(),
        ours: _exercise(archived: true),
        theirs: _exercise(archived: true, primary: ['chest']),
        aggregateType: 'custom-exercise',
      );

      expect(merged!['isArchived'], isTrue);
      expect(merged['primaryMuscles'], ['chest']);
    });

    test('fremd archiviert bei eigener Änderung ist ein Konflikt', () {
      expect(
        threeWayMerge(
          base: _exercise(),
          ours: _exercise(equipment: 'Kabel'),
          theirs: _exercise(archived: true),
          aggregateType: 'custom-exercise',
        ),
        isNull,
      );
    });
  });
}
