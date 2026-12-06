import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/body/user_profile.dart';
import 'package:gainer_mobile/domain/models/nutrition/caffeine_settings.dart';
import 'package:gainer_mobile/domain/models/nutrition/nutrition.dart'
    show NutritionTime;
import 'package:gainer_mobile/domain/models/training/unknown_wire_value_exception.dart';
import 'package:gainer_mobile/domain/models/training/workout_input.dart';

/// 09:00 UTC: Auch in UTC+14 ist noch der 30.11. (23:00).
final _today = DateTime.utc(2026, 11, 30, 9);

void main() {
  group('Grenzen', () {
    test('Randwerte und leere Felder gelten', () {
      const profile = UserProfile(
        birthDate: '1900-01-01',
        heightCm: 250,
        sex: ProfileSex.female,
        maxHeartRateBpm: 100,
        restingHeartRateBpm: 120,
        weightUnit: WeightUnit.lbs,
      );
      expect(profile.validate(_today), isEmpty);
      expect(const UserProfile().validate(_today), isEmpty);
      expect(
        const UserProfile(
          birthDate: '2026-11-30',
          heightCm: 180.5,
        ).validate(_today),
        isEmpty,
      );
    });

    for (final (label, profile, field) in [
      ('Größe 99', const UserProfile(heightCm: 99), 'heightCm'),
      ('Größe 251', const UserProfile(heightCm: 251), 'heightCm'),
      ('Größe 180,25', const UserProfile(heightCm: 180.25), 'heightCm'),
      ('Max-HF 99', const UserProfile(maxHeartRateBpm: 99), 'maxHeartRateBpm'),
      (
        'Max-HF 251',
        const UserProfile(maxHeartRateBpm: 251),
        'maxHeartRateBpm',
      ),
      (
        'Ruhepuls 29',
        const UserProfile(restingHeartRateBpm: 29),
        'restingHeartRateBpm',
      ),
      (
        'Ruhepuls 121',
        const UserProfile(restingHeartRateBpm: 121),
        'restingHeartRateBpm',
      ),
      (
        'Geburtsdatum morgen',
        const UserProfile(birthDate: '2026-12-01'),
        'birthDate',
      ),
      (
        'Geburtsdatum vor 1900',
        const UserProfile(birthDate: '1899-12-31'),
        'birthDate',
      ),
      (
        'kein Kalendertag',
        const UserProfile(birthDate: '2026-02-30'),
        'birthDate',
      ),
    ]) {
      test('$label wird abgelehnt', () {
        expect(profile.validate(_today).keys, [field]);
        expect(
          () => profile.requireValid(_today),
          throwsA(isA<UserProfileValidationException>()),
        );
      });
    }

    test('das Geburtsdatum reicht wie auf dem Server bis heute in UTC+14, '
        'unabhängig von der lokalen Zeitzone', () {
      // 10:00 UTC ist in UTC+14 schon der 01.12.
      final now = DateTime.utc(2026, 11, 30, 10);
      expect(UserProfileLimits.latestBirthDate(now), '2026-12-01');
      expect(UserProfileLimits.latestBirthDate(now.toLocal()), '2026-12-01');
      expect(const UserProfile(birthDate: '2026-12-01').validate(now), isEmpty);
      expect(const UserProfile(birthDate: '2026-12-02').validate(now).keys, [
        'birthDate',
      ]);
    });
  });

  group('Alter', () {
    test('zählt vollendete Jahre', () {
      const profile = UserProfile(birthDate: '1990-05-17');
      expect(profile.ageOn(DateTime(2026, 5, 16)), 35);
      expect(profile.ageOn(DateTime(2026, 5, 17)), 36);
      expect(profile.ageOn(DateTime(1990, 5, 16)), isNull);
      expect(const UserProfile().ageOn(_today), isNull);
    });

    test('29. Februar zählt ab dem 1. März wie auf dem Server', () {
      const profile = UserProfile(birthDate: '2000-02-29');
      expect(profile.ageOn(DateTime(2027, 2, 28)), 26);
      expect(profile.ageOn(DateTime(2027, 3, 1)), 27);
      expect(profile.ageOn(DateTime(2028, 2, 29)), 28);
    });
  });

  test('fehlende Pflichtangaben in Feldreihenfolge', () {
    expect(const UserProfile().missingRequired, requiredProfileFields);
    expect(
      const UserProfile(heightCm: 180, maxHeartRateBpm: 190).missingRequired,
      [UserProfileField.birthDate, UserProfileField.sex],
    );
    expect(
      const UserProfile(
        birthDate: '1990-01-01',
        heightCm: 180,
        sex: ProfileSex.male,
      ).missingRequired,
      isEmpty,
    );
  });

  test('JSON hin und zurück mit Sync-Namen; leere Einheit bleibt leer', () {
    const profile = UserProfile(
      birthDate: '1990-05-17',
      heightCm: 180.5,
      sex: ProfileSex.male,
      maxHeartRateBpm: 190,
      initializedFields: {UserProfileField.sex, UserProfileField.heightCm},
    );
    final json = profile.toJson();
    expect(json, {
      'birthDate': '1990-05-17',
      'heightCm': 180.5,
      'sex': 'Male',
      'maxHeartRateBpm': 190,
      'restingHeartRateBpm': null,
      'weightUnit': null,
      'caffeineHalfLifeHours': null,
      'caffeineBedtime': null,
      'caffeineToleranceMilligrams': null,
      'initializedFields': ['heightCm', 'sex'],
    });
    expect(UserProfile.fromJson(json), profile);
    expect(profile.effectiveWeightUnit, WeightUnit.kg);
    expect(
      UserProfile.fromJson({'weightUnit': 'Lb', 'heightCm': 180}).weightUnit,
      WeightUnit.lbs,
    );
  });

  group('Koffein', () {
    test('leer wirkt als 5 h, 23:00 und 30 mg', () {
      final effective = const UserProfile().caffeine.effective;
      expect(effective.halfLifeHours, 5);
      expect(effective.bedtime, const NutritionTime(23, 0));
      expect(effective.toleranceMilligrams, 30);
    });

    test('Grenzen und Schritte', () {
      String? halfLife(double hours) => const UserProfile()
          .withCaffeine(CaffeineSettingsValues(halfLifeHours: hours))
          .validate(DateTime.utc(2026, 12, 6))['caffeineHalfLifeHours'];
      String? tolerance(int mg) => const UserProfile()
          .withCaffeine(CaffeineSettingsValues(toleranceMilligrams: mg))
          .validate(DateTime.utc(2026, 12, 6))['caffeineToleranceMilligrams'];

      for (final valid in [1.5, 2, 6.5, 10]) {
        expect(halfLife(valid.toDouble()), isNull, reason: '$valid h');
      }
      for (final invalid in [1.0, 10.5, 5.2]) {
        expect(halfLife(invalid), isNotNull, reason: '$invalid h');
      }
      for (final valid in [0, 5, 30, 200]) {
        expect(tolerance(valid), isNull, reason: '$valid mg');
      }
      for (final invalid in [-5, 12, 205]) {
        expect(tolerance(invalid), isNotNull, reason: '$invalid mg');
      }
    });

    test('JSON hin und zurück, Schlafenszeit als „HH:mm“', () {
      final profile = const UserProfile(heightCm: 180).withCaffeine(
        const CaffeineSettingsValues(
          halfLifeHours: 6.5,
          bedtime: NutritionTime(22, 30),
          toleranceMilligrams: 50,
        ),
      );
      final json = profile.toJson();
      expect(json, containsPair('caffeineHalfLifeHours', 6.5));
      expect(json, containsPair('caffeineBedtime', '22:30'));
      expect(json, containsPair('caffeineToleranceMilligrams', 50));
      expect(UserProfile.fromJson(json), profile);
    });

    test('Übernahme einzelner Felder lässt die übrigen', () {
      final current = const UserProfile().withCaffeine(
        const CaffeineSettingsValues(halfLifeHours: 7, toleranceMilligrams: 40),
      );
      final next = current.withFieldsFrom(
        const UserProfile().withCaffeine(
          const CaffeineSettingsValues(halfLifeHours: 3),
        ),
        {UserProfileField.caffeineHalfLifeHours},
      );
      expect(next.caffeine.halfLifeHours, 3);
      expect(next.caffeine.toleranceMilligrams, 40);
      expect(
        next.marking({UserProfileField.caffeineHalfLifeHours}).caffeine,
        next.caffeine,
      );
    });
  });

  test('unbekannte Werte aus dem Sync verlangen ein Update', () {
    expect(
      () => UserProfile.fromJson({'sex': 'Other'}),
      throwsA(isA<UnknownWireValueException>()),
    );
    expect(
      () => UserProfile.fromJson({'weightUnit': 'Stone'}),
      throwsA(isA<UnknownWireValueException>()),
    );
  });

  test('füllbar sind nur leere, nie gesetzte oder geleerte Felder', () {
    const current = UserProfile(
      heightCm: 180,
      initializedFields: {
        UserProfileField.heightCm,
        UserProfileField.restingHeartRateBpm,
      },
    );
    const device = UserProfile(
      heightCm: 175,
      restingHeartRateBpm: 55,
      maxHeartRateBpm: 190,
      weightUnit: WeightUnit.lbs,
    );
    final fillable = current.fillableFrom(device);
    expect(fillable, {
      UserProfileField.maxHeartRateBpm,
      UserProfileField.weightUnit,
    });

    final filled = current.withFieldsFrom(device, fillable).marking(fillable);
    expect(filled.heightCm, 180);
    expect(filled.restingHeartRateBpm, isNull);
    expect(filled.maxHeartRateBpm, 190);
    expect(filled.weightUnit, WeightUnit.lbs);
    expect(filled.initializedFields, {
      UserProfileField.heightCm,
      UserProfileField.restingHeartRateBpm,
      UserProfileField.maxHeartRateBpm,
      UserProfileField.weightUnit,
    });
  });
}
