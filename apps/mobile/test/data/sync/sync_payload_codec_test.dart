import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/local/local_mutation.dart';
import 'package:gainer_mobile/data/repositories/sync/sync_payload_codec.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart';
import 'package:gainer_mobile/domain/models/training/unknown_wire_value_exception.dart';

const _accountId = '11111111-1111-4111-8111-111111111111';
const _aggregateId = '22222222-2222-4222-8222-222222222222';

LocalMutation _mutation(
  String type,
  LocalMutationOperation operation,
  Object? body,
) => LocalMutation(
  mutationId: '33333333-3333-4333-8333-333333333333',
  accountId: _accountId,
  aggregateType: type,
  aggregateId: _aggregateId,
  sequence: 1,
  status: LocalMutationStatus.pending,
  createdAtUtc: DateTime.utc(2026),
  operation: operation,
  baseVersion: 1,
  body: body,
);

void main() {
  group('user profile', () {
    const values = {
      'birthDate': '1990-05-17',
      'heightCm': 180.5,
      'sex': 'Male',
      'maxHeartRateBpm': 190,
      'restingHeartRateBpm': null,
      'weightUnit': 'Lb',
      'caffeineHalfLifeHours': 6.5,
      'caffeineBedtime': '22:30',
      'caffeineToleranceMilligrams': null,
    };

    test('sends only the profile values, the named fields and the mode', () {
      final mutation = _mutation(
        'user-profile',
        LocalMutationOperation.update,
        null,
      );
      final body = <String, dynamic>{
        'values': {
          ...values,
          'initializedFields': ['sex'],
          'extra': 1,
        },
        'explicitFields': ['heightCm', 'restingHeartRateBpm'],
        'fillMissingOnly': false,
        'initializedFields': ['sex'],
      };

      expect(
        SyncPayloadCodec.serverOperation(mutation, body),
        'saveUserProfile',
      );
      expect(SyncPayloadCodec.serverPayload(mutation, body, 3), {
        'userProfileId': _aggregateId,
        'baseVersion': 3,
        'values': values,
        'explicitFields': ['heightCm', 'restingHeartRateBpm'],
        'fillMissingOnly': false,
      });
    });

    test('a fill keeps its mode and a change without fields names none', () {
      final mutation = _mutation(
        'user-profile',
        LocalMutationOperation.create,
        null,
      );
      final fill =
          SyncPayloadCodec.serverPayload(mutation, {
                'values': values,
                'explicitFields': ['heightCm'],
                'fillMissingOnly': true,
              }, 0)!
              as Map<String, Object?>;
      expect(fill['fillMissingOnly'], isTrue);
      expect(fill.containsKey('explicitFields'), isFalse);

      // A body that lost its mode (e.g. a generic merge) sends no field list;
      // the server rejects it instead of overwriting every field.
      final lost =
          SyncPayloadCodec.serverPayload(mutation, {...values}, 2)!
              as Map<String, Object?>;
      expect(lost.containsKey('explicitFields'), isFalse);
      expect(lost['fillMissingOnly'], isFalse);
    });

    test('flattens the snapshot and needs an update for unknown values', () {
      expect(
        SyncPayloadCodec.normalizeSnapshot('UserProfile', {
          'userProfileId': _aggregateId,
          'values': values,
          'initializedFields': ['heightCm', 'sex'],
          'createdAtUtc': '2026-11-30T09:00:00Z',
          'updatedAtUtc': '2026-11-30T09:05:00Z',
          'version': 4,
        }),
        {
          ...values,
          'initializedFields': ['heightCm', 'sex'],
          'createdAtUtc': '2026-11-30T09:00:00Z',
          'updatedAtUtc': '2026-11-30T09:05:00Z',
        },
      );
      expect(
        () => SyncPayloadCodec.normalizeSnapshot('UserProfile', {
          'values': {...values, 'sex': 'Other'},
          'initializedFields': <String>[],
        }),
        throwsA(isA<UnknownWireValueException>()),
      );
    });
  });

  test('maps every backend resource name to its local aggregate type', () {
    expect(
      [
        'BodyGoal',
        'DailyCheckIn',
        'CustomExercise',
        'TrainingPlan',
        'TrainingSchedule',
        'Workout',
        'NutritionDay',
        'ReusableMeal',
        'NutritionTargetSchedule',
        'UserProfile',
      ].map(SyncPayloadCodec.aggregateTypeForResource).toList(),
      [
        'body-goal',
        'daily-check-in',
        'custom-exercise',
        'training-plan',
        'training-schedule',
        'workout',
        'nutrition-day',
        'reusable-meal',
        'nutrition-target-schedule',
        'user-profile',
      ],
    );
    expect(
      SyncPayloadCodec.aggregateTypeForResource('WorkoutRotation'),
      isNull,
    );
    expect(
      SyncPayloadCodec.aggregateTypeForResource('WorkoutTemplate'),
      isNull,
    );
    expect(
      SyncPayloadCodec.aggregateTypeForResource('ExerciseCategory'),
      isNull,
    );
  });

  test(
    'normalizes check-in and exercise values and preserves body-goal fields',
    () {
      final checkIn =
          SyncPayloadCodec.normalizeSnapshot('DailyCheckIn', {
                'checkInId': _aggregateId,
                'version': 3,
                'localDate': '2026-01-01',
                'values': {'weightKg': 80, 'steps': 1000},
                'createdAtUtc': '2026-01-01T10:00:00Z',
                'updatedAtUtc': '2026-01-01T10:00:00Z',
              })!
              as Map<String, dynamic>;
      expect(checkIn['weightKg'], 80);
      expect(checkIn['steps'], 1000);
      final checkInPayload =
          SyncPayloadCodec.serverPayload(
                _mutation(
                  'daily-check-in',
                  LocalMutationOperation.create,
                  checkIn,
                ),
                checkIn,
                0,
              )!
              as Map<String, dynamic>;
      expect(checkInPayload['values'], {'weightKg': 80, 'steps': 1000});

      final composition =
          SyncPayloadCodec.normalizeSnapshot('DailyCheckIn', {
                'checkInId': _aggregateId,
                'version': 4,
                'localDate': '2026-01-01',
                'values': {
                  'weightKg': 80,
                  'bodyFatPercent': 15.2,
                  'leanBodyMassKg': 67.8,
                },
                'createdAtUtc': '2026-01-01T10:00:00Z',
                'updatedAtUtc': '2026-01-01T10:00:00Z',
              })!
              as Map<String, dynamic>;
      expect(composition['bodyFatPercent'], 15.2);
      final compositionPayload =
          SyncPayloadCodec.serverPayload(
                _mutation(
                  'daily-check-in',
                  LocalMutationOperation.create,
                  composition,
                ),
                composition,
                0,
              )!
              as Map<String, dynamic>;
      expect(compositionPayload['values'], {
        'weightKg': 80,
        'bodyFatPercent': 15.2,
        'leanBodyMassKg': 67.8,
      });

      final exercise =
          SyncPayloadCodec.normalizeSnapshot('CustomExercise', {
                'exerciseId': _aggregateId,
                'version': 2,
                'values': {
                  'name': 'Row',
                  'description': null,
                  'targetMuscle': 'back',
                  'muscleGroup': 'upper-body',
                  'equipment': 'cable',
                },
                'isArchived': false,
                'createdAtUtc': '2026-01-01T10:00:00Z',
                'updatedAtUtc': '2026-01-01T10:00:00Z',
              })!
              as Map<String, dynamic>;
      final exercisePayload =
          SyncPayloadCodec.serverPayload(
                _mutation(
                  'custom-exercise',
                  LocalMutationOperation.create,
                  exercise,
                ),
                exercise,
                0,
              )!
              as Map<String, dynamic>;
      expect(exercisePayload['values']['name'], 'Row');
      expect(exercisePayload['values']['equipment'], 'cable');

      final goal =
          SyncPayloadCodec.normalizeSnapshot('BodyGoal', {
                'goalId': _aggregateId,
                'version': 5,
                'kind': 'gain',
                'startWeightKg': 80,
                'targetWeightKg': 85,
                'startDate': '2026-01-01',
                'targetDate': null,
                'createdAtUtc': '2026-01-01T10:00:00Z',
                'endedAtUtc': null,
              })!
              as Map<String, dynamic>;
      final goalPayload =
          SyncPayloadCodec.serverPayload(
                _mutation('body-goal', LocalMutationOperation.update, goal),
                goal,
                5,
              )!
              as Map<String, dynamic>;
      expect(goalPayload['goalId'], _aggregateId);
      expect(goalPayload['targetWeightKg'], 85);
    },
  );

  test(
    'preserves nutrition source metadata including barcode through edit DTO',
    () {
      final source = {
        'nutritionDayId': _aggregateId,
        'version': 2,
        'localDate': '2026-01-01',
        'entries': [
          {
            'entryId': 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
            'meal': 'breakfast',
            'position': 0,
            'productName': 'Oats',
            'brand': null,
            'amountGrams': 50,
            'portion': {'pieceGrams': 25, 'pieceCount': 2},
            'totals': {'kilocalories': 190},
            'per100Grams': {
              'kilocalories': 380,
              'proteinGrams': 13,
              'carbohydrateGrams': 68,
              'fatGrams': 7,
              'saltGrams': 0.9,
              'fiberGrams': 10,
            },
            'source': {
              'provider': 'OpenFoodFacts',
              'barcode': '4001234567890',
              'retrievedAtUtc': '2026-01-01T10:00:00Z',
              'basisGrams': 100,
            },
          },
        ],
      };
      final working =
          SyncPayloadCodec.normalizeSnapshot('NutritionDay', source)!
              as Map<String, dynamic>;
      final payload =
          SyncPayloadCodec.serverPayload(
                _mutation(
                  'nutrition-day',
                  LocalMutationOperation.update,
                  working,
                ),
                working,
                2,
              )!
              as Map<String, dynamic>;
      final entry = (payload['entries'] as List).single as Map;
      expect(entry['entryId'], 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
      expect(entry['kilocaloriesPer100Grams'], 380);
      expect(entry['saltGramsPer100Grams'], 0.9);
      expect(entry['fiberGramsPer100Grams'], 10);
      expect(entry['pieceGrams'], 25);
      expect(entry['pieceCount'], 2);
      expect(entry['source'], (source['entries'] as List).single['source']);

      // Ohne Salz wird das Feld weggelassen, damit ältere Server nichts sehen.
      final withoutSalt = Map<String, dynamic>.from(working);
      final plainEntry = Map<String, dynamic>.from(
        (working['entries'] as List).single as Map,
      );
      plainEntry['per100Grams'] =
          Map<String, dynamic>.from(plainEntry['per100Grams'] as Map)
            ..remove('saltGrams')
            ..remove('fiberGrams');
      withoutSalt['entries'] = [plainEntry];
      final plainPayload =
          SyncPayloadCodec.serverPayload(
                _mutation(
                  'nutrition-day',
                  LocalMutationOperation.update,
                  withoutSalt,
                ),
                withoutSalt,
                2,
              )!
              as Map<String, dynamic>;
      expect(
        ((plainPayload['entries'] as List).single as Map).containsKey(
          'saltGramsPer100Grams',
        ),
        isFalse,
      );
      expect(
        ((plainPayload['entries'] as List).single as Map).containsKey(
          'fiberGramsPer100Grams',
        ),
        isFalse,
      );
    },
  );

  group('caffeine', () {
    NutritionEntry entry(String id, int position, double? caffeine) =>
        NutritionEntry(
          entryId: id,
          meal: NutritionMeal.breakfast,
          position: position,
          productName: 'Espresso',
          brand: null,
          amountGrams: 60,
          per100Grams: NutritionTotals(
            kilocalories: 2,
            caffeineMilligrams: caffeine,
          ),
          source: null,
          localTime: const NutritionTime(8, 0),
        );

    Map<String, dynamic> payload(String type, Map<String, dynamic> body) =>
        SyncPayloadCodec.serverPayload(
              _mutation(type, LocalMutationOperation.update, body),
              body,
              2,
            )!
            as Map<String, dynamic>;

    test('a day entry sends caffeine per 100 g only with a value', () {
      final day = NutritionDay(
        localDate: '2026-12-06',
        entries: [
          entry('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 0, 133),
          entry('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 1, null),
        ],
      );
      final entries =
          payload(
                'nutrition-day',
                Map<String, dynamic>.from(day.toJson()),
              )['entries']
              as List;

      expect(entries.first['caffeineMilligramsPer100Grams'], 133);
      expect(
        (entries.last as Map).containsKey('caffeineMilligramsPer100Grams'),
        isFalse,
      );
    });

    test('a template entry sends caffeine per 100 g only with a value', () {
      final template = NutritionDayTemplate(
        templateId: _aggregateId,
        name: 'Arbeitstag',
        dayKind: null,
        entries: [
          entry('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 0, 45),
          entry('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 1, null),
        ],
      );
      final entries =
          payload(
                'nutrition-day-template',
                Map<String, dynamic>.from(template.toJson()),
              )['entries']
              as List;

      expect(entries.first['caffeineMilligramsPer100Grams'], 45);
      expect(
        (entries.last as Map).containsKey('caffeineMilligramsPer100Grams'),
        isFalse,
      );
    });

    test('a meal component sends caffeine per 100 g only with a value', () {
      Map<String, Object?> component(String id, int position, double? mg) =>
          ReusableMealComponent(
            componentId: id,
            position: position,
            name: 'Cola',
            brand: null,
            amountGrams: 330,
            per100Grams: NutritionTotals(
              kilocalories: 41,
              caffeineMilligrams: mg,
            ),
            source: null,
          ).toJson();
      final components =
          payload('reusable-meal', {
                'name': 'Menü',
                'description': null,
                'standardPortion': 1,
                'status': 'Active',
                'components': [
                  component('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 0, 10.6),
                  component('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 1, null),
                ],
              })['components']
              as List;

      expect(components.first['caffeineMilligramsPer100Grams'], 10.6);
      expect(
        (components.last as Map).containsKey('caffeineMilligramsPer100Grams'),
        isFalse,
      );
    });

    test('the server snapshot keeps caffeine per 100 g', () {
      final working =
          SyncPayloadCodec.normalizeSnapshot('NutritionDay', {
                'nutritionDayId': _aggregateId,
                'version': 2,
                'localDate': '2026-12-06',
                'entries': [
                  {
                    'entryId': 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
                    'meal': 'Breakfast',
                    'position': 0,
                    'productName': 'Espresso',
                    'brand': null,
                    'amountGrams': 60,
                    'localTime': '08:00',
                    'totals': {'kilocalories': 1.2},
                    'per100Grams': {
                      'kilocalories': 2,
                      'caffeineMilligrams': 133,
                    },
                    'source': null,
                  },
                ],
              })!
              as Map<String, dynamic>;
      final day = NutritionDay.fromJson(working);

      expect(day.entries.single.per100Grams.caffeineMilligrams, 133);
      expect(day.totals.caffeineMilligrams, 79.8);
      final entries = payload('nutrition-day', working)['entries'] as List;
      expect(entries.single['caffeineMilligramsPer100Grams'], 133);
    });
  });

  test('sends reusable meal preparation notes only when set', () {
    Map<String, dynamic> payload(String? notes) {
      final body = {
        'name': 'Hähnchen',
        'description': null,
        'preparationNotes': notes,
        'standardPortion': 1,
        'status': 'Active',
        'components': <Object?>[],
      };
      return SyncPayloadCodec.serverPayload(
            _mutation('reusable-meal', LocalMutationOperation.update, body),
            body,
            3,
          )!
          as Map<String, dynamic>;
    }

    expect(
      payload('190 °C\n26 Min.'),
      containsPair('preparationNotes', '190 °C\n26 Min.'),
    );
    expect(payload(null).containsKey('preparationNotes'), isFalse);
  });

  test(
    'keeps reusable component and nutrition-target version snapshots editable',
    () {
      final meal =
          SyncPayloadCodec.normalizeSnapshot('ReusableMeal', {
                'reusableMealId': _aggregateId,
                'version': 3,
                'name': 'Oats',
                'description': null,
                'standardPortion': 1,
                'status': 'Active',
                'components': [
                  {
                    'componentId': 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
                    'position': 0,
                    'name': 'Oats',
                    'brand': null,
                    'amountGrams': 50,
                    'per100Grams': {
                      'kilocalories': 380,
                      'proteinGrams': 13,
                      'carbohydrateGrams': 68,
                      'fatGrams': 7,
                      'fiberGrams': 10,
                    },
                    'source': {
                      'provider': 'OpenFoodFacts',
                      'barcode': '4001234567890',
                      'retrievedAtUtc': '2026-01-01T10:00:00Z',
                      'basisGrams': 100,
                    },
                  },
                ],
              })!
              as Map<String, dynamic>;
      final mealPayload =
          SyncPayloadCodec.serverPayload(
                _mutation('reusable-meal', LocalMutationOperation.update, meal),
                meal,
                3,
              )!
              as Map<String, dynamic>;
      final component = (mealPayload['components'] as List).single as Map;
      expect(component['componentId'], 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
      expect(component['source']['barcode'], '4001234567890');
      expect(component['fiberGramsPer100Grams'], 10);

      final schedule =
          SyncPayloadCodec.normalizeSnapshot('NutritionTargetSchedule', {
                'nutritionTargetScheduleId': _aggregateId,
                'version': 6,
                'versions': [
                  {
                    'targetVersionId': 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
                    'name': 'Maintenance',
                    'category': 'maintenance',
                    'effectiveFrom': '2026-01-01',
                    'effectiveUntil': null,
                    'inputMode': 'grams',
                    'kilocalories': 2200,
                    'proteinGrams': 150,
                    'carbohydrateGrams': 250,
                    'fatGrams': 70,
                    'proteinPercent': null,
                    'carbohydratePercent': null,
                    'fatPercent': null,
                    'origin': 'manual',
                    'algorithmVersion': null,
                    'reason': null,
                    'fiberGrams': 25,
                  },
                ],
              })!
              as Map<String, dynamic>;
      final targetPayload =
          SyncPayloadCodec.serverPayload(
                _mutation(
                  'nutrition-target-schedule',
                  LocalMutationOperation.update,
                  schedule,
                ),
                schedule,
                6,
              )!
              as Map<String, dynamic>;
      expect(
        (targetPayload['versions'] as List).single['targetVersionId'],
        'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
      );
      expect((targetPayload['versions'] as List).single['fiberGrams'], 25);
    },
  );

  test('sends body goal and derivation only for calculated targets', () {
    Map<String, dynamic> version(String id, String origin) => {
      'targetVersionId': id,
      'name': 'Ziel',
      'category': 'Custom',
      'effectiveFrom': '2026-10-01',
      'effectiveUntil': null,
      'inputMode': 'Grams',
      'kilocalories': 2200,
      'proteinGrams': 150,
      'carbohydrateGrams': 250,
      'fatGrams': 70,
      'proteinPercent': null,
      'carbohydratePercent': null,
      'fatPercent': null,
      'origin': origin,
      'algorithmVersion': origin == 'Calculated' ? 'kcal-calc-v1' : null,
      'reason': origin == 'Calculated' ? 'Erhaltung' : null,
      if (origin == 'Calculated') ...{
        'bodyGoalId': 'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
        'derivation': {
          'algorithmVersion': 'kcal-calc-v1',
          'inputs': <String, Object?>{},
          'results': {'tdeeKcal': 2587},
        },
      },
    };
    final body = {
      'versions': [
        version('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'Manual'),
        version('dddddddd-dddd-4ddd-8ddd-dddddddddddd', 'Calculated'),
      ],
    };
    final payload =
        SyncPayloadCodec.serverPayload(
              _mutation(
                'nutrition-target-schedule',
                LocalMutationOperation.update,
                body,
              ),
              body,
              3,
            )!
            as Map<String, dynamic>;
    final [manual, calculated] = (payload['versions'] as List)
        .cast<Map<String, dynamic>>();
    expect(manual.containsKey('bodyGoalId'), isFalse);
    expect(manual.containsKey('derivation'), isFalse);
    expect(calculated['origin'], 'Calculated');
    expect(calculated['bodyGoalId'], 'cccccccc-cccc-4ccc-8ccc-cccccccccccc');
    expect((calculated['derivation'] as Map)['results'], {'tdeeKcal': 2587});
  });

  test('always sends the activity adjustment switch', () {
    Map<String, dynamic> version(String id, {bool? activityAdjustment}) => {
      'targetVersionId': id,
      'name': 'Ziele',
      'category': 'Custom',
      'effectiveFrom': '2026-10-01',
      'effectiveUntil': null,
      'inputMode': 'Grams',
      'kilocalories': 2200,
      'proteinGrams': 150,
      'carbohydrateGrams': 250,
      'fatGrams': 70,
      'proteinPercent': null,
      'carbohydratePercent': null,
      'fatPercent': null,
      'origin': 'Manual',
      'algorithmVersion': null,
      'reason': null,
      'activityAdjustment': ?activityAdjustment,
    };
    final body = {
      'versions': [
        version('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb'),
        version(
          'dddddddd-dddd-4ddd-8ddd-dddddddddddd',
          activityAdjustment: true,
        ),
      ],
    };
    final payload =
        SyncPayloadCodec.serverPayload(
              _mutation(
                'nutrition-target-schedule',
                LocalMutationOperation.update,
                body,
              ),
              body,
              3,
            )!
            as Map<String, dynamic>;
    // Ohne Feld behielte der Server den gespeicherten Wert; aus muss also
    // ausdrücklich false sein.
    expect(
      [
        for (final item in payload['versions'] as List)
          (item as Map)['activityAdjustment'],
      ],
      [false, true],
    );
  });
}
