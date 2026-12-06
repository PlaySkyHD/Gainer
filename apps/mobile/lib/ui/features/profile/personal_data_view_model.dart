import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/profile/personal_data.dart';
import '../../../data/repositories/profile/profile_repository.dart'
    show ProfileSaveException;
import '../../../domain/models/body/user_profile.dart';
import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/nutrition/caffeine_settings.dart';
import '../../../domain/models/nutrition/nutrition.dart' show NutritionTime;
import '../../../domain/models/training/workout_input.dart' show WeightUnit;
import '../../core/german_date_time.dart';

/// Kurzname eines Pflichtfelds, z. B. für „Persönliche Daten fehlen: Größe“.
String personalDataFieldLabel(UserProfileField field) => switch (field) {
  UserProfileField.birthDate => 'Geburtsdatum',
  UserProfileField.heightCm => 'Größe',
  UserProfileField.sex => 'Geschlecht',
  UserProfileField.maxHeartRateBpm => 'Max. Herzfrequenz',
  UserProfileField.restingHeartRateBpm => 'Ruhepuls',
  UserProfileField.weightUnit => 'Gewichtseinheit',
  UserProfileField.caffeineHalfLifeHours => 'Halbwertszeit',
  UserProfileField.caffeineBedtime => 'Schlafenszeit',
  UserProfileField.caffeineToleranceMilligrams => 'Toleranz',
};

/// „Persönliche Daten fehlen: Größe, Geschlecht“.
String personalDataMissingText(List<UserProfileField> missing) =>
    'Persönliche Daten fehlen: '
    '${missing.map(personalDataFieldLabel).join(', ')}';

/// `YYYY-MM-DD` → „14. März 1998“, immer mit Jahr.
String formatBirthDate(String isoDate) => switch (DateTime.tryParse(isoDate)) {
  // Ein Bezugsjahr weit vor jedem Geburtsdatum erzwingt die Jahreszahl.
  final date? => formatGermanDate(date, today: DateTime(1)),
  null => isoDate,
};

/// Stand und Änderungen der Seite „Persönliche Daten“. Jede Änderung wird
/// sofort über das Profil gespeichert, offline lokal; der Sync übernimmt den
/// Rest.
class PersonalDataViewModel extends ChangeNotifier {
  PersonalDataViewModel(this.personalData) {
    personalData.state.addListener(_onState);
    unawaited(personalData.ready);
  }

  final PersonalData personalData;
  bool _disposed = false;

  PersonalDataState get state => personalData.state.value;
  UserProfile get profile => state.values;
  DateTime get today => personalData.clock();

  /// Feld, dessen Speichern gerade läuft.
  UserProfileField? get saving => _saving;
  UserProfileField? _saving;

  /// „Fehlt“ nur bei bestätigtem Profilstand, wie Karte und Punkt.
  bool isMissing(UserProfileField field) =>
      state.missingRequired.contains(field);

  /// „14. März 1998“; `null` ohne Geburtsdatum.
  String? get birthDateLabel => switch (profile.birthDate) {
    final birth? => formatBirthDate(birth),
    null => null,
  };

  /// „28 Jahre“ unter dem Geburtsdatum; `null` ohne Geburtsdatum.
  String? get ageLabel {
    if (profile.birthDate == null) return null;
    final age = profile.ageOn(today);
    if (age == null) return null;
    return age == 1 ? '1 Jahr' : '$age Jahre';
  }

  /// „In Cardio war Alter 34 hinterlegt“, solange das Geburtsdatum fehlt.
  String? get legacyAgeHint => switch (state.legacyAgeHint) {
    final age? => 'In Cardio war Alter $age hinterlegt',
    null => null,
  };

  /// Startwert des Datumswählers: das Geburtsdatum, sonst der 1. Januar des
  /// Jahres zum alten Alter aus Cardio, sonst vor 30 Jahren.
  DateTime get birthDatePickerStart {
    if (profile.birthDate case final birth?) return DateTime.parse(birth);
    final years = state.legacyAgeHint ?? 30;
    return DateTime(today.year - years);
  }

  DateTime get birthDateMinimum => DateTime(1900);
  DateTime get birthDateMaximum => DateTime(today.year, today.month, today.day);

  /// „180,5 cm“; `null` ohne Größe.
  String? get heightLabel => switch (profile.heightCm) {
    final cm? => '${formatGermanNumber(cm)} cm',
    null => null,
  };

  /// „190 bpm“; `null` ohne Eintrag.
  String? get maxHeartRateLabel => switch (profile.maxHeartRateBpm) {
    final bpm? => '$bpm bpm',
    null => null,
  };

  /// Ohne Eintrag „geschätzt 192 bpm (aus dem Alter)“, sonst `null`.
  String? get maxHeartRateEstimate {
    if (profile.maxHeartRateBpm != null) return null;
    return switch (state.estimatedMaxHeartRateOn(today)) {
      final bpm? => 'geschätzt $bpm bpm (aus dem Alter)',
      null => null,
    };
  }

  String? get restingHeartRateLabel => switch (profile.restingHeartRateBpm) {
    final bpm? => '$bpm bpm',
    null => null,
  };

  WeightUnit get weightUnit => state.weightUnit;

  /// Speichert das Geburtsdatum; liefert einen Fehlertext oder `null`.
  Future<String?> saveBirthDate(DateTime day) =>
      _save(UserProfileField.birthDate, UserProfile(birthDate: _isoDate(day)));

  Future<String?> saveHeight(double? cm) =>
      _save(UserProfileField.heightCm, UserProfile(heightCm: cm));

  Future<String?> saveSex(ProfileSex sex) =>
      _save(UserProfileField.sex, UserProfile(sex: sex));

  Future<String?> saveMaxHeartRate(int? bpm) => _save(
    UserProfileField.maxHeartRateBpm,
    UserProfile(maxHeartRateBpm: bpm),
  );

  Future<String?> saveRestingHeartRate(int? bpm) => _save(
    UserProfileField.restingHeartRateBpm,
    UserProfile(restingHeartRateBpm: bpm),
  );

  Future<String?> saveWeightUnit(WeightUnit unit) =>
      _save(UserProfileField.weightUnit, UserProfile(weightUnit: unit));

  /// Gespeicherte Koffein-Einstellungen; leere Werte wirken als Standard.
  CaffeineSettingsValues get caffeineValues => profile.caffeine;

  /// Wirksame Koffein-Einstellungen, Standardwerte eingesetzt.
  CaffeineSettings get caffeine => profile.caffeine.effective;

  /// „5 h“, „6,5 h“.
  String get caffeineHalfLifeLabel =>
      formatCaffeineHalfLife(caffeine.halfLifeHours);

  /// „23:00“.
  String get caffeineBedtimeLabel => caffeine.bedtime.format();

  /// „30 mg“.
  String get caffeineToleranceLabel => '${caffeine.toleranceMilligrams} mg';

  Future<String?> saveCaffeineHalfLife(double? hours) => _save(
    UserProfileField.caffeineHalfLifeHours,
    const UserProfile().withCaffeine(
      CaffeineSettingsValues(halfLifeHours: hours),
    ),
  );

  Future<String?> saveCaffeineBedtime(NutritionTime? bedtime) => _save(
    UserProfileField.caffeineBedtime,
    const UserProfile().withCaffeine(CaffeineSettingsValues(bedtime: bedtime)),
  );

  Future<String?> saveCaffeineTolerance(int? milligrams) => _save(
    UserProfileField.caffeineToleranceMilligrams,
    const UserProfile().withCaffeine(
      CaffeineSettingsValues(toleranceMilligrams: milligrams),
    ),
  );

  Future<String?> _save(UserProfileField field, UserProfile values) async {
    _saving = field;
    _notify();
    try {
      await personalData.save(values, {field});
      return null;
    } on UserProfileValidationException catch (error) {
      return error.fields[field.name] ?? _failed;
    } on ProfileSaveException catch (error) {
      return error.message;
    } on Object {
      return _failed;
    } finally {
      _saving = null;
      _notify();
    }
  }

  static const _failed = 'Die Angabe konnte nicht gespeichert werden.';

  void _onState() => _notify();

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    personalData.state.removeListener(_onState);
    super.dispose();
  }
}

String _isoDate(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

/// Halbwertszeit wie „5 h“ oder „6,5 h“.
String formatCaffeineHalfLife(double hours) => '${formatGermanNumber(hours)} h';
