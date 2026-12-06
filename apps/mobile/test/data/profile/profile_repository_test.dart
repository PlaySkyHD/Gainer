import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/local/local_aggregate.dart';
import 'package:gainer_mobile/data/repositories/profile/profile_repository.dart';
import 'package:gainer_mobile/data/repositories/sync/local_sync_store.dart';
import 'package:gainer_mobile/data/services/local/local_database.dart';
import 'package:gainer_mobile/domain/models/body/user_profile.dart';
import 'package:gainer_mobile/domain/models/nutrition/caffeine_settings.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart'
    show NutritionTime;
import 'package:gainer_mobile/domain/models/training/workout_input.dart';

import '../../support/contract_fixture.dart';

const _accountId = 'b1234567-1234-4234-8234-123456789abc';

String _id(int value) =>
    '00000000-0000-4000-8000-${value.toString().padLeft(12, '0')}';

void main() {
  late LocalDatabase database;
  late LocalSyncStore store;
  late ProfileRepository profiles;
  var counter = 0x100;

  setUp(() {
    counter = 0x100;
    database = LocalDatabase(NativeDatabase.memory());
    store = LocalSyncStore(database: database, accountId: _accountId);
    profiles = ProfileRepository(
      store: store,
      ids: () => _id(counter++),
      clock: () => DateTime.utc(2026, 11, 30, 9),
    );
  });

  tearDown(() => database.close());

  group('feste Profil-ID wie auf dem Server', () {
    for (final testCase in loadFixtureCases('user-profile-id.json')) {
      test(testCase['name']! as String, () {
        expect(
          userProfileId(testCase['userId']! as String),
          testCase['expected'],
        );
      });
    }
  });

  test('ohne Speichern gibt es kein Profil', () async {
    expect(await profiles.readProfile(), isNull);
  });

  test('speichert nur die genannten Felder und markiert sie', () async {
    const edit = UserProfile(
      heightCm: 182.5,
      sex: ProfileSex.male,
      maxHeartRateBpm: 199,
    );
    final saved = await profiles.saveProfile(
      edit,
      fields: {UserProfileField.heightCm, UserProfileField.sex},
    );

    expect(saved.heightCm, 182.5);
    expect(saved.sex, ProfileSex.male);
    expect(saved.maxHeartRateBpm, isNull);
    expect(saved.initializedFields, {
      UserProfileField.heightCm,
      UserProfileField.sex,
    });
    expect(await profiles.readProfile(), saved);

    final row = (await store.readOutbox()).single;
    expect(row.aggregateType, userProfileAggregateType);
    expect(row.aggregateId, profiles.profileId);
    expect(row.aggregateId, userProfileId(_accountId));
    expect(row.baseVersion, isNull);
    expect(row.body, {
      'values': {
        'birthDate': null,
        'heightCm': 182.5,
        'sex': 'Male',
        'maxHeartRateBpm': null,
        'restingHeartRateBpm': null,
        'weightUnit': null,
        'caffeineHalfLifeHours': null,
        'caffeineBedtime': null,
        'caffeineToleranceMilligrams': null,
      },
      'explicitFields': ['heightCm', 'sex'],
      'fillMissingOnly': false,
    });
  });

  test('Leeren ist eine Änderung; jede bleibt ein eigener Eintrag', () async {
    await profiles.saveProfile(
      const UserProfile(restingHeartRateBpm: 58, weightUnit: WeightUnit.lbs),
      fields: {
        UserProfileField.restingHeartRateBpm,
        UserProfileField.weightUnit,
      },
    );
    final cleared = await profiles.saveProfile(
      const UserProfile(),
      fields: {UserProfileField.restingHeartRateBpm},
    );

    expect(cleared.restingHeartRateBpm, isNull);
    expect(cleared.weightUnit, WeightUnit.lbs);
    expect(
      cleared.initializedFields,
      contains(UserProfileField.restingHeartRateBpm),
    );
    final rows = await store.readOutbox();
    expect(rows, hasLength(2));
    expect(
      rows.last.body,
      containsPair('explicitFields', ['restingHeartRateBpm']),
    );
    expect(
      (rows.last.body! as Map)['values'],
      containsPair('restingHeartRateBpm', null),
    );

    // Ein leeres, nie gesetztes Feld leeren markiert es trotzdem.
    await profiles.saveProfile(
      const UserProfile(),
      fields: {UserProfileField.birthDate},
    );
    expect(await store.readOutbox(), hasLength(3));
    // Unverändert und schon markiert: nichts zu speichern.
    await profiles.saveProfile(
      const UserProfile(),
      fields: {UserProfileField.birthDate},
    );
    expect(await store.readOutbox(), hasLength(3));
  });

  test('Koffein-Einstellungen: nur geänderte Felder gehen hinaus', () async {
    final saved = await profiles.saveProfile(
      const UserProfile().withCaffeine(
        const CaffeineSettingsValues(
          halfLifeHours: 6.5,
          bedtime: NutritionTime(22, 30),
        ),
      ),
      fields: {
        UserProfileField.caffeineHalfLifeHours,
        UserProfileField.caffeineBedtime,
      },
    );

    expect(saved.caffeine.effective.halfLifeHours, 6.5);
    expect(saved.caffeine.effective.bedtime, const NutritionTime(22, 30));
    // Die Toleranz bleibt leer und wirkt als Standard.
    expect(saved.caffeine.toleranceMilligrams, isNull);
    expect(saved.caffeine.effective.toleranceMilligrams, 30);
    expect(await profiles.readProfile(), saved);

    final body = (await store.readOutbox()).single.body! as Map;
    expect(body['explicitFields'], [
      'caffeineHalfLifeHours',
      'caffeineBedtime',
    ]);
    expect(body['values'], containsPair('caffeineHalfLifeHours', 6.5));
    expect(body['values'], containsPair('caffeineBedtime', '22:30'));
    expect(body['values'], containsPair('caffeineToleranceMilligrams', null));

    // Eine andere Änderung nennt die Koffein-Felder nicht und lässt sie.
    final other = await profiles.saveProfile(
      const UserProfile(heightCm: 180),
      fields: {UserProfileField.heightCm},
    );
    expect(other.caffeine.halfLifeHours, 6.5);
    expect(
      (await store.readOutbox()).last.body,
      containsPair('explicitFields', ['heightCm']),
    );
  });

  test('ungültige Koffein-Einstellungen speichern nichts', () async {
    for (final caffeine in const [
      CaffeineSettingsValues(halfLifeHours: 1),
      CaffeineSettingsValues(halfLifeHours: 10.5),
      CaffeineSettingsValues(halfLifeHours: 5.2),
      CaffeineSettingsValues(toleranceMilligrams: 205),
      CaffeineSettingsValues(toleranceMilligrams: 12),
      CaffeineSettingsValues(toleranceMilligrams: -5),
    ]) {
      await expectLater(
        profiles.saveProfile(
          const UserProfile().withCaffeine(caffeine),
          fields: UserProfileField.values.toSet(),
        ),
        throwsA(isA<UserProfileValidationException>()),
      );
    }
    expect(await store.readOutbox(), isEmpty);
  });

  test('ungültige Werte speichern nichts', () async {
    for (final profile in [
      const UserProfile(heightCm: 99),
      const UserProfile(heightCm: 251),
      const UserProfile(birthDate: '2026-12-01'),
      const UserProfile(maxHeartRateBpm: 251),
      const UserProfile(restingHeartRateBpm: 29),
    ]) {
      await expectLater(
        profiles.saveProfile(profile, fields: UserProfileField.values.toSet()),
        throwsA(isA<UserProfileValidationException>()),
      );
    }
    expect(await store.readOutbox(), isEmpty);
    expect(await profiles.readProfile(), isNull);
  });

  test('Übernahme füllt nur leere, nie gesetzte Felder und bleibt '
      'eine Übernahme', () async {
    await profiles.saveProfile(
      const UserProfile(heightCm: 180),
      fields: {UserProfileField.heightCm, UserProfileField.restingHeartRateBpm},
    );
    final filled = await profiles.fillMissing(
      const UserProfile(
        heightCm: 175,
        restingHeartRateBpm: 55,
        maxHeartRateBpm: 190,
        weightUnit: WeightUnit.lbs,
      ),
    );

    expect(filled.heightCm, 180);
    expect(filled.restingHeartRateBpm, isNull);
    expect(filled.maxHeartRateBpm, 190);
    expect(filled.weightUnit, WeightUnit.lbs);
    final rows = await store.readOutbox();
    expect(rows, hasLength(2));
    expect(rows.last.body, {
      'values': {
        'birthDate': null,
        'heightCm': null,
        'sex': null,
        'maxHeartRateBpm': 190,
        'restingHeartRateBpm': null,
        'weightUnit': 'Lb',
        'caffeineHalfLifeHours': null,
        'caffeineBedtime': null,
        'caffeineToleranceMilligrams': null,
      },
      'fillMissingOnly': true,
    });

    // Doppelte Ausführung: nichts mehr zu füllen, kein weiterer Eintrag.
    await profiles.fillMissing(
      const UserProfile(maxHeartRateBpm: 170, weightUnit: WeightUnit.kg),
    );
    expect(await store.readOutbox(), hasLength(2));
    expect((await profiles.readProfile())!.maxHeartRateBpm, 190);
  });

  test('ein dazwischenkommender Stand wird neu gelesen', () async {
    await profiles.saveProfile(
      const UserProfile(heightCm: 170),
      fields: {UserProfileField.heightCm},
    );
    var raced = false;
    profiles.beforeCommitForTesting = () async {
      if (raced) return;
      raced = true;
      final envelope = await store.readAggregate(
        userProfileAggregateType,
        profiles.profileId,
      );
      // Ein Pull schreibt den Serverstand mit gesetztem Geschlecht.
      await database
          .into(database.localResources)
          .insertOnConflictUpdate(
            LocalResourcesCompanion.insert(
              aggregateType: userProfileAggregateType,
              aggregateId: profiles.profileId,
              envelopeJson: LocalAggregateEnvelope<Object?>(
                aggregateId: envelope!.aggregateId,
                serverSnapshot: null,
                workingCopy: {
                  ...(envelope.workingCopy! as Map<String, Object?>),
                  'sex': 'Female',
                  'initializedFields': ['heightCm', 'sex'],
                },
                serverVersion: null,
                optimisticVersion: envelope.optimisticVersion + 1,
                syncState: LocalSyncState.pending,
              ).encode(),
              updatedAtEpochMs: 1,
            ),
          );
    };

    final saved = await profiles.fillMissing(
      const UserProfile(sex: ProfileSex.male, maxHeartRateBpm: 188),
    );

    expect(raced, isTrue);
    expect(saved.sex, ProfileSex.female);
    expect(saved.maxHeartRateBpm, 188);
    expect(
      (await store.readOutbox()).last.body,
      containsPair('values', containsPair('sex', null)),
    );
  });

  test('watchProfile meldet jede Änderung', () async {
    final seen = <UserProfile?>[];
    final subscription = profiles.watchProfile().listen(seen.add);
    await pumpEventQueue();
    await profiles.saveProfile(
      const UserProfile(heightCm: 181),
      fields: {UserProfileField.heightCm},
    );
    await pumpEventQueue();
    await subscription.cancel();

    expect(seen.first, isNull);
    expect(seen.last?.heightCm, 181);
  });
}
