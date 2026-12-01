enum BodyGoalKind { bulk, maintain, cut }

enum BodyWeightUnit { kilograms, pounds }

const _invalidCalendarDayMessage = 'Ungültiger Kalendertag.';

class BodyTrackingValidationException implements Exception {
  const BodyTrackingValidationException(this.fields);

  final Map<String, String> fields;

  @override
  String toString() => 'BodyTrackingValidationException($fields)';
}

class BodyGoal {
  const BodyGoal({
    required this.kind,
    required this.startWeightKg,
    required this.targetWeightKg,
    required this.startDate,
    required this.targetDate,
    required this.createdAtUtc,
    required this.endedAtUtc,
  });

  final BodyGoalKind kind;
  final double startWeightKg;
  final double targetWeightKg;
  final String startDate;
  final String? targetDate;
  final String createdAtUtc;
  final String? endedAtUtc;

  bool get isActive => endedAtUtc == null;

  factory BodyGoal.fromJson(Map<String, dynamic> json) => BodyGoal(
    kind: BodyGoalKind.values.firstWhere(
      (value) => value.name == (json['kind'] as String).toLowerCase(),
      orElse: () => throw const FormatException('Unknown body goal kind.'),
    ),
    startWeightKg: _number(json, 'startWeightKg'),
    targetWeightKg: _number(json, 'targetWeightKg'),
    startDate: _requiredString(json, 'startDate'),
    targetDate: json['targetDate'] as String?,
    createdAtUtc: _requiredString(json, 'createdAtUtc'),
    endedAtUtc: json['endedAtUtc'] as String?,
  );

  Map<String, Object?> toJson() => {
    'kind': switch (kind) {
      BodyGoalKind.bulk => 'Bulk',
      BodyGoalKind.maintain => 'Maintain',
      BodyGoalKind.cut => 'Cut',
    },
    'startWeightKg': startWeightKg,
    'targetWeightKg': targetWeightKg,
    'startDate': startDate,
    'targetDate': targetDate,
    'createdAtUtc': createdAtUtc,
    'endedAtUtc': endedAtUtc,
  };
}

class DailyCheckIn {
  const DailyCheckIn({
    required this.localDate,
    required this.weightKg,
    required this.caloriesKcal,
    required this.proteinGrams,
    required this.carbohydrateGrams,
    required this.fatGrams,
    required this.steps,
    required this.sleepMinutes,
    this.restingHeartRateBpm,
    this.restingHrvMs,
    this.bodyFatPercent,
    this.leanBodyMassKg,
    required this.createdAtUtc,
    required this.updatedAtUtc,
  });

  final String localDate;
  final double weightKg;
  final double? caloriesKcal;
  final double? proteinGrams;
  final double? carbohydrateGrams;
  final double? fatGrams;
  final int? steps;
  final int? sleepMinutes;

  /// Ruhepuls (25–150 bpm) und HRV als RMSSD (1–300 ms) aus der HRV-Messung.
  final int? restingHeartRateBpm;
  final int? restingHrvMs;

  /// Körperfett in Prozent (2–70) und fettfreie Masse in kg (> 0, unter dem
  /// Gewicht), gemessen oder eingegeben. Berechnete Werte werden nie gespeichert.
  final double? bodyFatPercent;
  final double? leanBodyMassKg;
  final String createdAtUtc;
  final String updatedAtUtc;

  factory DailyCheckIn.fromJson(Map<String, dynamic> json) => DailyCheckIn(
    localDate: _requiredString(json, 'localDate'),
    weightKg: _number(json, 'weightKg'),
    caloriesKcal: _nullableNumber(json, 'caloriesKcal'),
    proteinGrams: _nullableNumber(json, 'proteinGrams'),
    carbohydrateGrams: _nullableNumber(json, 'carbohydrateGrams'),
    fatGrams: _nullableNumber(json, 'fatGrams'),
    steps: json['steps'] as int?,
    sleepMinutes: json['sleepMinutes'] as int?,
    restingHeartRateBpm: (json['restingHeartRateBpm'] as num?)?.toInt(),
    restingHrvMs: (json['restingHrvMs'] as num?)?.toInt(),
    bodyFatPercent: _nullableNumber(json, 'bodyFatPercent'),
    leanBodyMassKg: _nullableNumber(json, 'leanBodyMassKg'),
    createdAtUtc: _requiredString(json, 'createdAtUtc'),
    updatedAtUtc: _requiredString(json, 'updatedAtUtc'),
  );

  Map<String, Object?> toJson() => {
    'localDate': localDate,
    'weightKg': weightKg,
    'caloriesKcal': caloriesKcal,
    'proteinGrams': proteinGrams,
    'carbohydrateGrams': carbohydrateGrams,
    'fatGrams': fatGrams,
    'steps': steps,
    'sleepMinutes': sleepMinutes,
    'restingHeartRateBpm': ?restingHeartRateBpm,
    'restingHrvMs': ?restingHrvMs,
    'bodyFatPercent': ?bodyFatPercent,
    'leanBodyMassKg': ?leanBodyMassKg,
    'createdAtUtc': createdAtUtc,
    'updatedAtUtc': updatedAtUtc,
  };
}

/// Ruhepuls und HRV eines Tages aus der HRV-Messung. [isPending]: Es gibt
/// noch keinen Check-in für den Tag, der Wert wartet lokal darauf.
class RestingEntry {
  const RestingEntry({
    required this.localDate,
    required this.restingHeartRateBpm,
    required this.restingHrvMs,
    this.isPending = false,
  });

  final String localDate;
  final int? restingHeartRateBpm;
  final int? restingHrvMs;
  final bool isPending;
}

String? validateBodyGoal({
  required BodyGoalKind kind,
  required double startWeightKg,
  required double targetWeightKg,
  required String startDate,
  required String? targetDate,
}) {
  final errors = <String, String>{};
  if (!startWeightKg.isFinite || startWeightKg <= 0) {
    errors['startWeightKg'] = 'Das Startgewicht muss positiv sein.';
  }
  if (!targetWeightKg.isFinite || targetWeightKg <= 0) {
    errors['targetWeightKg'] = 'Das Zielgewicht muss positiv sein.';
  }
  if (!_validDate(startDate)) errors['startDate'] = _invalidCalendarDayMessage;
  if (targetDate != null && !_validDate(targetDate)) {
    errors['targetDate'] = _invalidCalendarDayMessage;
  } else if (targetDate != null && targetDate.compareTo(startDate) < 0) {
    errors['targetDate'] = 'Das Zieldatum darf nicht vor dem Start liegen.';
  }
  if (errors.isNotEmpty) {
    throw BodyTrackingValidationException(errors);
  }
  return null;
}

/// Eingabewerte eines Tages-Check-ins; `null` heißt „nicht angegeben“.
class DailyCheckInInput {
  const DailyCheckInInput({
    required this.localDate,
    required this.weightKg,
    this.caloriesKcal,
    this.proteinGrams,
    this.carbohydrateGrams,
    this.fatGrams,
    this.steps,
    this.sleepMinutes,
    this.restingHeartRateBpm,
    this.restingHrvMs,
    this.bodyFatPercent,
    this.leanBodyMassKg,
    this.clearBodyFat = false,
    this.clearLeanBodyMass = false,
  });

  final String localDate;
  final double weightKg;
  final double? caloriesKcal;
  final double? proteinGrams;
  final double? carbohydrateGrams;
  final double? fatGrams;
  final int? steps;
  final int? sleepMinutes;
  final int? restingHeartRateBpm;
  final int? restingHrvMs;
  final double? bodyFatPercent;
  final double? leanBodyMassKg;

  /// Bewusst geleert: speichert null statt den bisherigen Wert zu behalten.
  final bool clearBodyFat;
  final bool clearLeanBodyMass;
}

/// Körperfett und fettfreie Masse aus dem Check-in-Formular. `null` heißt
/// „nicht angegeben“ (Bestand bleibt); `clear…` leert den Bestand ausdrücklich.
class BodyCompositionInput {
  const BodyCompositionInput({
    this.bodyFatPercent,
    this.leanBodyMassKg,
    this.clearBodyFat = false,
    this.clearLeanBodyMass = false,
  });

  static const none = BodyCompositionInput();

  final double? bodyFatPercent;
  final double? leanBodyMassKg;
  final bool clearBodyFat;
  final bool clearLeanBodyMass;
}

void validateDailyCheckIn(DailyCheckInInput input) {
  final localDate = input.localDate;
  final weightKg = input.weightKg;
  final steps = input.steps;
  final sleepMinutes = input.sleepMinutes;
  final restingHeartRateBpm = input.restingHeartRateBpm;
  final restingHrvMs = input.restingHrvMs;
  final errors = <String, String>{};
  if (!_validDate(localDate)) errors['localDate'] = _invalidCalendarDayMessage;
  if (!weightKg.isFinite || weightKg <= 0) {
    errors['weightKg'] = 'Das Gewicht muss positiv sein.';
  }
  _validateNutritionValues(errors, [
    ('caloriesKcal', input.caloriesKcal),
    ('proteinGrams', input.proteinGrams),
    ('carbohydrateGrams', input.carbohydrateGrams),
    ('fatGrams', input.fatGrams),
  ]);
  if (steps != null && steps < 0) {
    errors['steps'] = 'Schritte dürfen nicht negativ sein.';
  }
  _validateOptionalRange(
    errors,
    'sleepMinutes',
    sleepMinutes,
    0,
    1440,
    'Schlaf muss zwischen 0 und 1440 Minuten liegen.',
  );
  _validateOptionalRange(
    errors,
    'restingHeartRateBpm',
    restingHeartRateBpm,
    25,
    150,
    'Der Ruhepuls muss zwischen 25 und 150 bpm liegen.',
  );
  _validateOptionalRange(
    errors,
    'restingHrvMs',
    restingHrvMs,
    1,
    300,
    'Die HRV muss zwischen 1 und 300 ms liegen.',
  );
  _validateBodyComposition(
    errors,
    weightKg,
    input.bodyFatPercent,
    input.leanBodyMassKg,
  );
  if (errors.isNotEmpty) {
    throw BodyTrackingValidationException(errors);
  }
}

/// Körperfett 2–70 %, fettfreie Masse > 0 und unter dem Gewicht.
void _validateBodyComposition(
  Map<String, String> errors,
  double weightKg,
  double? bodyFatPercent,
  double? leanBodyMassKg,
) {
  if (bodyFatPercent != null &&
      (!bodyFatPercent.isFinite || bodyFatPercent < 2 || bodyFatPercent > 70)) {
    errors['bodyFatPercent'] = 'Körperfett muss zwischen 2 und 70 % liegen.';
  }
  if (leanBodyMassKg != null &&
      (!leanBodyMassKg.isFinite ||
          leanBodyMassKg <= 0 ||
          (weightKg.isFinite && leanBodyMassKg >= weightKg))) {
    errors['leanBodyMassKg'] =
        'Die fettfreie Masse muss positiv und kleiner als das Gewicht sein.';
  }
}

/// Fettfreie Masse aus Gewicht und Körperfett (nur Anzeige, nie gespeichert).
double leanBodyMassFromBodyFat(double weightKg, double bodyFatPercent) =>
    weightKg * (1 - bodyFatPercent / 100);

/// Körperfett in Prozent aus Gewicht und fettfreier Masse (nur Anzeige).
double bodyFatFromLeanBodyMass(double weightKg, double leanBodyMassKg) =>
    100 * (1 - leanBodyMassKg / weightKg);

void _validateNutritionValues(
  Map<String, String> errors,
  List<(String, double?)> values,
) {
  for (final (name, value) in values) {
    if (value != null && (!value.isFinite || value < 0)) {
      errors[name] = 'Der Wert darf nicht negativ sein.';
    }
  }
}

void _validateOptionalRange(
  Map<String, String> errors,
  String key,
  int? value,
  int min,
  int max,
  String message,
) {
  if (value != null && (value < min || value > max)) errors[key] = message;
}

double weightForDisplay(double kilograms, BodyWeightUnit unit) =>
    unit == BodyWeightUnit.kilograms ? kilograms : kilograms * 2.2046226218;

double weightToKilograms(double value, BodyWeightUnit unit) =>
    unit == BodyWeightUnit.kilograms ? value : value / 2.2046226218;

bool _validDate(String value) {
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) return false;
  final parsed = DateTime.tryParse(value);
  return parsed != null &&
      '${parsed.year.toString().padLeft(4, '0')}-'
              '${parsed.month.toString().padLeft(2, '0')}-'
              '${parsed.day.toString().padLeft(2, '0')}' ==
          value;
}

String _requiredString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String || value.isEmpty) {
    throw FormatException('Invalid $key.');
  }
  return value;
}

double _number(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is num && value.toDouble().isFinite) return value.toDouble();
  throw FormatException('Invalid $key.');
}

double? _nullableNumber(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) {
    return null;
  }
  if (value is num && value.toDouble().isFinite) return value.toDouble();
  throw FormatException('Invalid $key.');
}
