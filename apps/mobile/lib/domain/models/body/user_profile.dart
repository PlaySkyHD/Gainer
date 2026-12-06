import '../nutrition/caffeine_settings.dart';
import '../nutrition/nutrition.dart' show NutritionTime, isValidLocalDate;
import '../training/unknown_wire_value_exception.dart';
import '../training/workout_input.dart' show WeightUnit;

/// Geschlecht für die Formeln des Kalorienrechners; die UI nennt es
/// „Geschlecht (für die Formel)“ und bietet genau diese beiden Werte.
enum ProfileSex {
  male('Male'),
  female('Female');

  const ProfileSex(this.wireName);

  final String wireName;
}

/// Die Felder des Profils; [name] ist der Name im Sync (camelCase).
enum UserProfileField {
  birthDate,
  heightCm,
  sex,
  maxHeartRateBpm,
  restingHeartRateBpm,
  weightUnit,
  caffeineHalfLifeHours,
  caffeineBedtime,
  caffeineToleranceMilligrams,
}

/// Angaben, die der Kalorienrechner braucht; #424 meldet sie als fehlend.
const requiredProfileFields = [
  UserProfileField.birthDate,
  UserProfileField.heightCm,
  UserProfileField.sex,
];

abstract final class UserProfileLimits {
  static const minHeightCm = 100;
  static const maxHeightCm = 250;
  static const minMaxHeartRateBpm = 100;
  static const maxMaxHeartRateBpm = 250;
  static const minRestingHeartRateBpm = 30;
  static const maxRestingHeartRateBpm = 120;
  static const minBirthDate = '1900-01-01';

  /// Spätestes Geburtsdatum zum Zeitpunkt [now]: der heutige Tag in der
  /// Zeitzone mit dem größten Vorsprung vor UTC (UTC+14), wie auf dem Server.
  /// So lehnt die App keinen Stand ab, den der Server angenommen hat.
  static String latestBirthDate(DateTime now) =>
      _isoDate(now.toUtc().add(const Duration(hours: 14)));
}

class UserProfileValidationException implements Exception {
  const UserProfileValidationException(this.fields);

  /// Fehler je Feldname (Sync-Name), Texte für den Nutzer.
  final Map<String, String> fields;

  @override
  String toString() => 'UserProfileValidationException($fields)';
}

/// Persönliche Daten, genau ein Profil je Konto und synchronisiert. Jedes
/// Feld darf leer sein. [initializedFields] führt der Server: Felder, die je
/// ausdrücklich gesetzt oder geleert wurden; die App setzt sie nie zurück.
class UserProfile {
  const UserProfile({
    this.birthDate,
    this.heightCm,
    this.sex,
    this.maxHeartRateBpm,
    this.restingHeartRateBpm,
    this.weightUnit,
    this.initializedFields = const {},
  }) : caffeine = CaffeineSettingsValues.empty;

  /// [base] mit den Koffein-Einstellungen [caffeine]; eigener Konstruktor,
  /// damit der allgemeine höchstens sieben Parameter hat.
  UserProfile._withCaffeine(UserProfile base, this.caffeine)
    : birthDate = base.birthDate,
      heightCm = base.heightCm,
      sex = base.sex,
      maxHeartRateBpm = base.maxHeartRateBpm,
      restingHeartRateBpm = base.restingHeartRateBpm,
      weightUnit = base.weightUnit,
      initializedFields = base.initializedFields;

  /// Dieselben Werte mit den Koffein-Einstellungen [values].
  UserProfile withCaffeine(CaffeineSettingsValues values) =>
      UserProfile._withCaffeine(this, values);

  /// Lokaler Kalendertag `YYYY-MM-DD`.
  final String? birthDate;
  final double? heightCm;
  final ProfileSex? sex;
  final int? maxHeartRateBpm;
  final int? restingHeartRateBpm;

  /// Gespeicherte Einheit; leer heißt „nicht gewählt“, siehe
  /// [effectiveWeightUnit].
  final WeightUnit? weightUnit;

  /// Halbwertszeit, Schlafenszeit und Toleranz der Koffeinkurve; leere Werte
  /// wirken als Standard ([CaffeineSettingsValues.effective]).
  final CaffeineSettingsValues caffeine;
  final Set<UserProfileField> initializedFields;

  /// Einheit für die Anzeige. Der Standard kg wird nie gespeichert, sonst
  /// sperrte er die Übernahme eines auf dem Gerät gewählten Werts.
  WeightUnit get effectiveWeightUnit => weightUnit ?? WeightUnit.kg;

  /// Vollendete Jahre am Kalendertag von [day]; `null` ohne Geburtsdatum oder
  /// vor der Geburt. Wer am 29. Februar geboren ist, wird in Jahren ohne
  /// diesen Tag am 1. März älter (wie der Server).
  int? ageOn(DateTime day) {
    final birth = _parseDate(birthDate);
    if (birth == null) return null;
    final on = (day.year, day.month, day.day);
    if (_compare(on, birth) < 0) return null;
    final beforeBirthday =
        on.$2 < birth.$2 || (on.$2 == birth.$2 && on.$3 < birth.$3);
    return on.$1 - birth.$1 - (beforeBirthday ? 1 : 0);
  }

  /// Pflichtangaben für den Rechner, die noch fehlen, in Feldreihenfolge.
  List<UserProfileField> get missingRequired => [
    for (final field in requiredProfileFields)
      if (valueOf(field) == null) field,
  ];

  Object? valueOf(UserProfileField field) => switch (field) {
    UserProfileField.birthDate => birthDate,
    UserProfileField.heightCm => heightCm,
    UserProfileField.sex => sex,
    UserProfileField.maxHeartRateBpm => maxHeartRateBpm,
    UserProfileField.restingHeartRateBpm => restingHeartRateBpm,
    UserProfileField.weightUnit => weightUnit,
    UserProfileField.caffeineHalfLifeHours => caffeine.halfLifeHours,
    UserProfileField.caffeineBedtime => caffeine.bedtime,
    UserProfileField.caffeineToleranceMilligrams =>
      caffeine.toleranceMilligrams,
  };

  /// Übernimmt [fields] aus [source], auch leere Werte; die übrigen bleiben.
  UserProfile withFieldsFrom(
    UserProfile source,
    Iterable<UserProfileField> fields,
  ) {
    final named = fields.toSet();
    T? pick<T>(UserProfileField field, T? own, T? other) =>
        named.contains(field) ? other : own;
    return UserProfile(
      birthDate: pick(UserProfileField.birthDate, birthDate, source.birthDate),
      heightCm: pick(UserProfileField.heightCm, heightCm, source.heightCm),
      sex: pick(UserProfileField.sex, sex, source.sex),
      maxHeartRateBpm: pick(
        UserProfileField.maxHeartRateBpm,
        maxHeartRateBpm,
        source.maxHeartRateBpm,
      ),
      restingHeartRateBpm: pick(
        UserProfileField.restingHeartRateBpm,
        restingHeartRateBpm,
        source.restingHeartRateBpm,
      ),
      weightUnit: pick(
        UserProfileField.weightUnit,
        weightUnit,
        source.weightUnit,
      ),
      initializedFields: initializedFields,
    ).withCaffeine(
      CaffeineSettingsValues(
        halfLifeHours: pick(
          UserProfileField.caffeineHalfLifeHours,
          caffeine.halfLifeHours,
          source.caffeine.halfLifeHours,
        ),
        bedtime: pick(
          UserProfileField.caffeineBedtime,
          caffeine.bedtime,
          source.caffeine.bedtime,
        ),
        toleranceMilligrams: pick(
          UserProfileField.caffeineToleranceMilligrams,
          caffeine.toleranceMilligrams,
          source.caffeine.toleranceMilligrams,
        ),
      ),
    );
  }

  /// Dieselben Werte mit [fields] zusätzlich als initialisiert markiert (die
  /// lokale Vorhersage dessen, was der Server markiert).
  UserProfile marking(Iterable<UserProfileField> fields) => UserProfile(
    birthDate: birthDate,
    heightCm: heightCm,
    sex: sex,
    maxHeartRateBpm: maxHeartRateBpm,
    restingHeartRateBpm: restingHeartRateBpm,
    weightUnit: weightUnit,
    initializedFields: {...initializedFields, ...fields},
  ).withCaffeine(caffeine);

  /// Felder, die leer und nie ausdrücklich gesetzt oder geleert wurden und in
  /// [source] einen Wert haben: genau die, die eine Übernahme füllen darf.
  Set<UserProfileField> fillableFrom(UserProfile source) => {
    for (final field in UserProfileField.values)
      if (!initializedFields.contains(field) &&
          valueOf(field) == null &&
          source.valueOf(field) != null)
        field,
  };

  /// Fehler je Feld (leer, wenn alles gilt); [now] ist der aktuelle Zeitpunkt
  /// ([UserProfileLimits.latestBirthDate]).
  Map<String, String> validate(DateTime now) {
    final errors = <String, String>{};
    final birth = birthDate;
    if (birth != null &&
        (!isValidLocalDate(birth) ||
            birth.compareTo(UserProfileLimits.minBirthDate) < 0 ||
            birth.compareTo(UserProfileLimits.latestBirthDate(now)) > 0)) {
      errors[UserProfileField.birthDate.name] =
          'Das Geburtsdatum muss zwischen dem 01.01.1900 und heute liegen.';
    }
    final height = heightCm;
    if (height != null &&
        (height < UserProfileLimits.minHeightCm ||
            height > UserProfileLimits.maxHeightCm ||
            !_hasAtMostOneDecimal(height))) {
      errors[UserProfileField.heightCm.name] =
          'Die Größe muss zwischen 100 und 250 cm liegen '
          '(höchstens eine Nachkommastelle).';
    }
    _checkRange(
      errors,
      UserProfileField.maxHeartRateBpm,
      maxHeartRateBpm,
      UserProfileLimits.minMaxHeartRateBpm,
      UserProfileLimits.maxMaxHeartRateBpm,
      'Die maximale Herzfrequenz',
    );
    _checkRange(
      errors,
      UserProfileField.restingHeartRateBpm,
      restingHeartRateBpm,
      UserProfileLimits.minRestingHeartRateBpm,
      UserProfileLimits.maxRestingHeartRateBpm,
      'Der Ruhepuls',
    );
    final halfLife = caffeine.halfLifeHours;
    if (halfLife != null && !CaffeineLimits.isValidHalfLife(halfLife)) {
      errors[UserProfileField.caffeineHalfLifeHours.name] =
          'Die Halbwertszeit muss zwischen 1,5 und 10 Stunden liegen '
          '(in Schritten von 0,5 Stunden).';
    }
    final tolerance = caffeine.toleranceMilligrams;
    if (tolerance != null && !CaffeineLimits.isValidTolerance(tolerance)) {
      errors[UserProfileField.caffeineToleranceMilligrams.name] =
          'Die Toleranz muss zwischen 0 und 200 mg liegen '
          '(in Schritten von 5 mg).';
    }
    return errors;
  }

  /// Wirft [UserProfileValidationException], wenn ein Wert nicht gilt.
  void requireValid(DateTime now) {
    final errors = validate(now);
    if (errors.isNotEmpty) throw UserProfileValidationException(errors);
  }

  /// Liest die lokale Arbeitskopie (flach, Werte wie im Sync).
  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
    birthDate: json['birthDate'] as String?,
    heightCm: (json['heightCm'] as num?)?.toDouble(),
    sex: profileSexFromWire(json['sex']),
    maxHeartRateBpm: (json['maxHeartRateBpm'] as num?)?.toInt(),
    restingHeartRateBpm: (json['restingHeartRateBpm'] as num?)?.toInt(),
    weightUnit: weightUnitFromWire(json['weightUnit']),
    initializedFields: {
      for (final name in (json['initializedFields'] as List?) ?? const [])
        ?_fieldNamed(name),
    },
  ).withCaffeine(_caffeineFromJson(json));

  /// Alle Werte mit Sync-Namen; leere Werte bleiben `null`. Die Schlafenszeit
  /// steht als „HH:mm“.
  Map<String, Object?> valuesJson() => {
    UserProfileField.birthDate.name: birthDate,
    UserProfileField.heightCm.name: heightCm,
    UserProfileField.sex.name: sex?.wireName,
    UserProfileField.maxHeartRateBpm.name: maxHeartRateBpm,
    UserProfileField.restingHeartRateBpm.name: restingHeartRateBpm,
    UserProfileField.weightUnit.name: weightUnitToWire(weightUnit),
    UserProfileField.caffeineHalfLifeHours.name: caffeine.halfLifeHours,
    UserProfileField.caffeineBedtime.name: caffeine.bedtime?.format(),
    UserProfileField.caffeineToleranceMilligrams.name:
        caffeine.toleranceMilligrams,
  };

  Map<String, Object?> toJson() => {
    ...valuesJson(),
    'initializedFields': [
      for (final field in UserProfileField.values)
        if (initializedFields.contains(field)) field.name,
    ],
  };

  @override
  bool operator ==(Object other) =>
      other is UserProfile &&
      other.birthDate == birthDate &&
      other.heightCm == heightCm &&
      other.sex == sex &&
      other.maxHeartRateBpm == maxHeartRateBpm &&
      other.restingHeartRateBpm == restingHeartRateBpm &&
      other.weightUnit == weightUnit &&
      other.caffeine == caffeine &&
      other.initializedFields.length == initializedFields.length &&
      other.initializedFields.containsAll(initializedFields);

  @override
  int get hashCode => Object.hash(
    birthDate,
    heightCm,
    sex,
    maxHeartRateBpm,
    restingHeartRateBpm,
    weightUnit,
    caffeine,
    Object.hashAllUnordered(initializedFields),
  );
}

/// `null` für einen leeren Wert; ein unbekannter Wert verlangt ein Update.
ProfileSex? profileSexFromWire(Object? value) {
  if (value == null) return null;
  for (final sex in ProfileSex.values) {
    if (sex.wireName == value) return sex;
  }
  throw UnknownWireValueException('Unknown profile sex.', value);
}

/// `Kg`/`Lb` im Sync; `null` für einen leeren Wert.
WeightUnit? weightUnitFromWire(Object? value) => switch (value) {
  null => null,
  'Kg' => WeightUnit.kg,
  'Lb' => WeightUnit.lbs,
  _ => throw UnknownWireValueException('Unknown weight unit.', value),
};

String? weightUnitToWire(WeightUnit? unit) => switch (unit) {
  null => null,
  WeightUnit.kg => 'Kg',
  WeightUnit.lbs => 'Lb',
};

/// Koffein-Einstellungen der flachen Arbeitskopie bzw. des Snapshots.
CaffeineSettingsValues _caffeineFromJson(Map<String, dynamic> json) =>
    CaffeineSettingsValues(
      halfLifeHours: (json[UserProfileField.caffeineHalfLifeHours.name] as num?)
          ?.toDouble(),
      bedtime: switch (json[UserProfileField.caffeineBedtime.name]) {
        null => null,
        final String value => NutritionTime.parse(value),
        final Object other => throw FormatException(
          'Invalid caffeine bedtime.',
          other,
        ),
      },
      toleranceMilligrams:
          (json[UserProfileField.caffeineToleranceMilligrams.name] as num?)
              ?.toInt(),
    );

UserProfileField? _fieldNamed(Object? name) {
  for (final field in UserProfileField.values) {
    if (field.name == name) return field;
  }
  return null;
}

void _checkRange(
  Map<String, String> errors,
  UserProfileField field,
  int? value,
  int min,
  int max,
  String label,
) {
  if (value != null && (value < min || value > max)) {
    errors[field.name] = '$label muss zwischen $min und $max bpm liegen.';
  }
}

bool _hasAtMostOneDecimal(double value) {
  final tenths = value * 10;
  return (tenths - tenths.round()).abs() < 1e-6;
}

String _isoDate(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

(int, int, int)? _parseDate(String? value) {
  if (value == null || !isValidLocalDate(value)) return null;
  final parts = value.split('-').map(int.parse).toList();
  return (parts[0], parts[1], parts[2]);
}

int _compare((int, int, int) left, (int, int, int) right) {
  if (left.$1 != right.$1) return left.$1.compareTo(right.$1);
  if (left.$2 != right.$2) return left.$2.compareTo(right.$2);
  return left.$3.compareTo(right.$3);
}
