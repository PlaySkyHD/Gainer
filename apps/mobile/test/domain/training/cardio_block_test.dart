import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_template.dart';
import 'package:gainer_mobile/domain/models/training/cardio_block.dart';
import 'package:gainer_mobile/domain/models/training/cardio_plan_completion.dart';
import 'package:gainer_mobile/domain/models/training/training_plan_model.dart';
import 'package:gainer_mobile/domain/models/training/workout_model.dart';
import 'package:gainer_mobile/domain/models/training/workout_rules.dart';
import 'package:gainer_mobile/domain/models/training/workout_validation.dart';

import 'training_fixtures.dart';

// Cardio-Blöcke im Plan und im Training: Modell, Grenzen, Start und „als Plan
// speichern“ sowie die Regel „erledigt“ aus der gemeinsamen Fixture.

/// Gemeinsame Vertrags-Fixture für App und Backend; relativ zu `apps/mobile`.
const _fixturePath = '../../contracts/fixtures/cardio-block-completion.v1.json';

const _warmup = PlanCardioBlock(
  cardioBlockId: 'c1',
  placement: CardioBlockPlacement.before,
  kind: CardioBlockKind.warmup,
  activityType: CardioActivityType.elliptical,
  targetMinutes: 5,
  intensity: 'locker, leichtes Anschwitzen',
);

const _cooldown = PlanCardioBlock(
  cardioBlockId: 'c2',
  placement: CardioBlockPlacement.after,
  kind: CardioBlockKind.cooldown,
  activityType: CardioActivityType.indoorCycling,
  targetMinutes: 10,
);

TrainingPlanModel _plan({List<PlanCardioBlock> cardio = const []}) =>
    TrainingPlanModel(
      planId: 'plan-push',
      name: 'Push',
      previousValueSource: PreviousValueSource.exercise,
      entries: const [
        PlanEntry(
          entryId: 'e1',
          exerciseId: 'base-bench',
          warmupSets: 0,
          workingSets: 3,
        ),
      ],
      cardioBlocks: cardio,
    );

DateTime _day(String value) {
  final date = DateTime.parse(value);
  return DateTime(date.year, date.month, date.day);
}

void main() {
  group('Fixture „erledigt“', () {
    final fixture = jsonDecode(
      File(_fixturePath).readAsStringSync(),
    ) as Map<String, Object?>;
    for (final item in fixture['cases']! as List<Object?>) {
      final testCase = item! as Map<String, Object?>;
      test('Fall ${testCase['name']}', () {
        final workout = testCase['workout']! as Map<String, Object?>;
        final blocks = [
          for (final raw in testCase['blocks']! as List<Object?>)
            if (raw case final Map<String, Object?> block)
              WorkoutCardioBlock(
                content: PlanCardioBlock(
                  cardioBlockId: block['cardioBlockId']! as String,
                  placement: CardioBlockPlacement.before,
                  kind: CardioBlockKind.warmup,
                  activityType: CardioActivityType.fromWireName(
                    block['activityType'],
                  ),
                  targetMinutes: 5,
                ),
                completed: block['completed']! as bool,
                planCardioBlockId: block['planCardioBlockId'] as String?,
              ),
        ];
        final sessions = [
          for (final raw in testCase['sessions']! as List<Object?>)
            if (raw case final Map<String, Object?> session)
              (
                sessionId: session['sessionId']! as String,
                activityType: CardioActivityType.fromWireName(
                  session['activityType'],
                ),
                startedAtUtc: DateTime.parse(
                  session['startedAtUtc']! as String,
                ),
                day: _day(session['localDay']! as String),
                cardioBlockId: session['cardioBlockId'] as String?,
              ),
        ];

        final byBlock = cardioSessionsByBlock(
          blocks,
          _day(workout['localDay']! as String),
          sessions,
        );

        expect([
          for (final block in blocks)
            {
              'doneBy': cardioBlockDoneBy(block, byBlock)?.wireName,
              'sessionId': byBlock[block.cardioBlockId],
            },
        ], testCase['expected']);
      });
    }
  });

  group('Ziel', () {
    test('Zone, Bereich und Vorlage überstehen Kopie und Sync-Format', () {
      const targets = <CardioBlockTarget>[
        CardioBlockRange(CardioZoneTarget(2)),
        CardioBlockRange(CardioBpmTarget(125, 140)),
        CardioBlockTemplate(CardioTemplate.norwegianId),
      ];
      for (final target in targets) {
        final block = _warmup.copyWith(target: () => target);
        final started = WorkoutCardioBlock.fromPlan(
          PlanCardioBlock.fromJson(
            jsonDecode(jsonEncode(block.toJson())) as Map<String, Object?>,
          ),
          'w1',
        );

        expect(started.target, target);
        expect(started.planCardioBlockId, block.cardioBlockId);
        expect(WorkoutCardioBlock.fromJson(started.toJson()), started);
        expect(started.toPlan('p1').target, target);
      }
    });

    test('„none“ und ein fehlendes Feld heißen kein Ziel', () {
      expect(CardioBlockTarget.fromJson(const {'type': 'none'}), isNull);
      expect(CardioBlockTarget.fromJson(null), isNull);
    });

    test('Dauer einer Vorlage: auf Minuten aufgerundet, 1 bis 180', () {
      CardioTemplate template(List<int> seconds) => CardioTemplate(
        id: 't',
        name: 'T',
        phases: [
          for (final value in seconds)
            CardioTemplatePhase(name: 'P', durationSeconds: value),
        ],
      );

      expect(CardioBlockTemplate.minutesOf(CardioTemplate.norwegian), 40);
      expect(CardioBlockTemplate.minutesOf(template([30])), 1);
      expect(CardioBlockTemplate.minutesOf(template([60, 30])), 2);
      expect(CardioBlockTemplate.minutesOf(template([3600, 3600, 3600])), 180);
      expect(
        CardioBlockTemplate.minutesOf(template([3600, 3600, 3600, 60])),
        180,
      );
    });
  });

  group('Cardio-Plan erledigt', () {
    final start = DateTime(2026, 12, 9, 18).toUtc();
    TrainingPlanModel cardioPlan({List<PlanEntry> entries = const []}) =>
        TrainingPlanModel(
          planId: 'plan-cardio',
          name: 'Ausdauer',
          previousValueSource: PreviousValueSource.exercise,
          entries: entries,
          cardioBlocks: const [_warmup, _cooldown],
        );
    CardioSession session(
      String? blockId,
      DateTime startedAtUtc, {
      String? completedPlanId,
    }) => CardioSession(
      sessionId: 's-$blockId-$startedAtUtc',
      startedAtUtc: startedAtUtc,
      endedAtUtc: startedAtUtc.add(const Duration(minutes: 10)),
      heartRateBpm: const [],
      rrIntervalsMs: const [],
      origin: CardioSessionOrigin(
        cardioBlockId: blockId,
        completedPlanId: completedPlanId,
      ),
      createdAtUtc: startedAtUtc,
      updatedAtUtc: startedAtUtc,
    );
    String? completed(
      CardioSession finished, {
      List<CardioSession> before = const [],
      TrainingPlanModel? plan,
    }) => planCompletedByCardio(
      finished,
      plans: [plan ?? cardioPlan()],
      sessions: before,
    );

    test('erst mit dem letzten Block am selben Tag', () {
      final first = session('c1', start);
      final second = session('c2', start.add(const Duration(minutes: 20)));

      expect(completed(first), isNull);
      expect(completed(second, before: [first]), 'plan-cardio');
      expect(
        completed(
          second,
          before: [session('c1', start.subtract(const Duration(days: 1)))],
        ),
        isNull,
      );
    });

    test('nur einmal am Tag, nach dem Löschen wieder', () {
      final first = session('c1', start);
      final second = session(
        'c2',
        start.add(const Duration(minutes: 20)),
        completedPlanId: 'plan-cardio',
      );
      final again = session('c1', start.add(const Duration(hours: 2)));

      expect(completed(again, before: [first, second]), isNull);
      // [second] gelöscht: Erst eine neue Einheit aus c2 erledigt den Plan.
      expect(completed(again, before: [first]), isNull);
      expect(
        completed(
          session('c2', start.add(const Duration(hours: 3))),
          before: [first, again],
        ),
        'plan-cardio',
      );
    });

    test('nicht ohne Bezug zum Plan und nicht mit Übungen', () {
      final first = session('c1', start);
      final second = session('c2', start);

      expect(completed(session(null, start), before: [first]), isNull);
      expect(completed(second, before: [session(null, start)]), isNull);
      expect(
        completed(
          second,
          before: [first],
          plan: cardioPlan(
            entries: const [
              PlanEntry(
                entryId: 'e1',
                exerciseId: 'base-bench',
                warmupSets: 0,
                workingSets: 3,
              ),
            ],
          ),
        ),
        isNull,
      );
    });
  });

  test('lokaler Tag ist der Kalendertag in der Gerätezeitzone', () {
    final instant = DateTime.utc(2026, 12, 9, 23, 30);
    final local = instant.toLocal();

    expect(localDayOf(instant), DateTime(local.year, local.month, local.day));
  });

  group('Modell', () {
    test('ein Stand ohne Ziel bleibt ohne Angabe, bis eines gesetzt ist', () {
      // Von einer älteren App-Version geschrieben: Der Server behält sein Ziel.
      final old = PlanCardioBlock.fromJson(_warmup.toJson()..remove('target'));
      Map<String, Object?> json(PlanCardioBlock block) => block.toJson();

      expect(json(old).containsKey('target'), isFalse);
      expect(
        json(old.copyWith(targetMinutes: 10, target: () => null))
            .containsKey('target'),
        isFalse,
      );
      const zone = CardioBlockRange(CardioZoneTarget(2));
      final set = old.copyWith(target: () => zone);
      expect(json(set)['target'], zone.toJson());
      final cleared = json(set.copyWith(target: () => null));
      expect(cleared.containsKey('target'), isTrue);
      expect(cleared['target'], isNull);
    });

    test('Vorlage als Ziel: nur IDs, die der Server kennt', () {
      bool valid(String id) => CardioBlockTemplate(id).isValid;

      expect(valid(CardioTemplate.norwegianId), isTrue);
      expect(valid('99999999-9999-4999-8999-999999999999'), isTrue);
      expect(valid('tpl-1733750000000'), isFalse);
      expect(valid(''), isFalse);
    });

    test('Plan ohne Feld (ältere Stände) hat keine Blöcke', () {
      final json = _plan().toJson()..remove('cardioBlocks');

      expect(TrainingPlanModel.fromJson(json).cardioBlocks, isEmpty);
    });

    test('Plan schreibt und liest Blöcke mit Wire-Namen', () {
      final json = _plan(cardio: const [_warmup, _cooldown]).toJson();

      expect(json['cardioBlocks'], [
        {
          'cardioBlockId': 'c1',
          'placement': 'before',
          'kind': 'warmup',
          'activityType': 'Elliptical',
          'targetMinutes': 5,
          'intensity': 'locker, leichtes Anschwitzen',
          'target': null,
        },
        {
          'cardioBlockId': 'c2',
          'placement': 'after',
          'kind': 'cooldown',
          'activityType': 'IndoorCycling',
          'targetMinutes': 10,
          'intensity': null,
          'target': null,
        },
      ]);
      expect(
        TrainingPlanModel.fromJson(json),
        _plan(cardio: const [_warmup, _cooldown]),
      );
    });

    test('Blöcke zählen beim Vergleich zweier Pläne', () {
      expect(_plan(cardio: const [_warmup]), isNot(_plan()));
    });

    test('Training liest den Haken, ohne Feld offen', () {
      final block = WorkoutCardioBlock.fromPlan(_warmup, 'w1');
      final json = block.copyWith(completed: true).toJson();

      expect(json['completed'], isTrue);
      expect(WorkoutCardioBlock.fromJson(json).completed, isTrue);
      expect(
        WorkoutCardioBlock.fromJson({...json}..remove('completed')).completed,
        isFalse,
      );
    });

    test('unbekannte Lage ist ein Formatfehler', () {
      expect(
        () => PlanCardioBlock.fromJson({..._warmup.toJson(), 'placement': 'x'}),
        throwsFormatException,
      );
    });
  });

  group('Grenzen', () {
    PlanCardioBlock withMinutes(int minutes) =>
        _warmup.copyWith(targetMinutes: minutes);

    Map<String, String> errors(TrainingPlanModel plan) {
      try {
        validateTrainingPlan(plan);
        return const {};
      } on WorkoutValidationException catch (error) {
        return error.fields;
      }
    }

    test('1 und 180 Minuten gelten, 0 und 181 nicht', () {
      expect(errors(_plan(cardio: [withMinutes(1)])), isEmpty);
      expect(errors(_plan(cardio: [withMinutes(180)])), isEmpty);
      expect(
        errors(_plan(cardio: [withMinutes(0)])),
        contains('cardioBlocks[0].targetMinutes'),
      );
      expect(
        errors(_plan(cardio: [withMinutes(181)])),
        contains('cardioBlocks[0].targetMinutes'),
      );
    });

    test('Hinweis bis 200 Zeichen', () {
      PlanCardioBlock withIntensity(int length) =>
          _warmup.copyWith(intensity: () => 'a' * length);

      expect(errors(_plan(cardio: [withIntensity(200)])), isEmpty);
      expect(
        errors(_plan(cardio: [withIntensity(201)])),
        contains('cardioBlocks[0].intensity'),
      );
    });

    test('höchstens 10 Blöcke mit eindeutiger ID', () {
      final ten = [
        for (var i = 0; i < 10; i++) _warmup.copyWith(cardioBlockId: 'c$i'),
      ];

      expect(errors(_plan(cardio: ten)), isEmpty);
      expect(
        errors(
          _plan(
            cardio: [
              ...ten,
              _warmup.copyWith(cardioBlockId: 'x'),
            ],
          ),
        ),
        contains('cardioBlocks'),
      );
      expect(
        errors(_plan(cardio: const [_warmup, _warmup])),
        contains('cardioBlocks[1].cardioBlockId'),
      );
    });

    test('ein Training prüft dieselben Grenzen', () {
      final training = workout(id: 'w', startedAt: fixtureNow).copyWith(
        cardioBlocks: [
          WorkoutCardioBlock.fromPlan(_warmup.copyWith(targetMinutes: 0), 'w1'),
        ],
      );

      expect(
        () => validateWorkout(training),
        throwsA(
          isA<WorkoutValidationException>().having(
            (error) => error.fields,
            'fields',
            contains('cardioBlocks[0].targetMinutes'),
          ),
        ),
      );
    });
  });

  group('Start und „als Plan speichern“', () {
    test('der Start kopiert die Blöcke mit neuen IDs, offen', () {
      final started = workoutFromPlan(
        _plan(cardio: const [_warmup, _cooldown]),
        [benchPress],
        sequentialIds(),
        fixtureNow,
      );

      expect(started.cardioBlocks, hasLength(2));
      final first = started.cardioBlocks.first;
      expect(first.cardioBlockId, isNot('c1'));
      expect(first.placement, CardioBlockPlacement.before);
      expect(first.kind, CardioBlockKind.warmup);
      expect(first.activityType, CardioActivityType.elliptical);
      expect(first.targetMinutes, 5);
      expect(first.intensity, 'locker, leichtes Anschwitzen');
      expect(first.completed, isFalse);
      expect(started.cardioBlocks.last.placement, CardioBlockPlacement.after);
    });

    test('ein Plan ohne Blöcke startet ein Training ohne Blöcke', () {
      final started = workoutFromPlan(
        _plan(),
        [benchPress],
        sequentialIds(),
        fixtureNow,
      );

      expect(started.cardioBlocks, isEmpty);
    });

    test('als Plan gespeichert behalten die Blöcke alles außer dem Haken', () {
      final training =
          workout(
            id: 'w',
            startedAt: fixtureNow,
            title: 'Push',
            exercises: [
              block('we', benchPress, [loggedSet('a', kg: 80, reps: 5)]),
            ],
          ).copyWith(
            cardioBlocks: [
              WorkoutCardioBlock.fromPlan(
                _warmup,
                'w1',
              ).copyWith(completed: true),
            ],
          );

      final result = planFromWorkout(training, const [], sequentialIds('p'));

      final saved = result.plan.cardioBlocks.single;
      expect(saved.cardioBlockId, isNot('w1'));
      expect(saved, _warmup.copyWith(cardioBlockId: saved.cardioBlockId));
    });
  });
}
