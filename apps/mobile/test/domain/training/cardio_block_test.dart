import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/cardio/cardio_session.dart';
import 'package:gainer_mobile/domain/models/training/cardio_block.dart';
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
        final block = testCase['block']! as Map<String, Object?>;
        final subject = WorkoutCardioBlock(
          cardioBlockId: 'b',
          placement: CardioBlockPlacement.before,
          kind: CardioBlockKind.warmup,
          activityType: CardioActivityType.fromWireName(block['activityType']),
          targetMinutes: 5,
          completed: block['completed']! as bool,
        );
        final sessions = [
          for (final raw in testCase['sessions']! as List<Object?>)
            if (raw case final Map<String, Object?> session)
              (
                activityType: CardioActivityType.fromWireName(
                  session['activityType'],
                ),
                day: _day(session['localDay']! as String),
              ),
        ];

        final doneBy = cardioBlockDoneBy(
          subject,
          _day(workout['localDay']! as String),
          sessions,
        );

        expect(doneBy?.wireName, testCase['expected']);
      });
    }
  });

  test('lokaler Tag ist der Kalendertag in der Gerätezeitzone', () {
    final instant = DateTime.utc(2026, 12, 9, 23, 30);
    final local = instant.toLocal();

    expect(localDayOf(instant), DateTime(local.year, local.month, local.day));
  });

  group('Modell', () {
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
        },
        {
          'cardioBlockId': 'c2',
          'placement': 'after',
          'kind': 'cooldown',
          'activityType': 'IndoorCycling',
          'targetMinutes': 10,
          'intensity': null,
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
