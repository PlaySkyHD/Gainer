import 'nutrition.dart' show NutritionTime;

/// Standardwerte der Koffeinkurve, solange das Profil keine eigenen nennt.
/// Spiegel von `CaffeineSettings` im Backend.
abstract final class CaffeineDefaults {
  /// Mittlere Halbwertszeit bei Gesunden (Spanne etwa 1,5 bis 9,5 h).
  static const halfLifeHours = 5.0;

  static const bedtime = NutritionTime(23, 0);

  /// Eigene Ableitung, kein Studienwert: Gardiner et al. 2023 (Sleep Med Rev
  /// 69:101764) empfehlen Kaffee (107 mg) mindestens 8,8 h und Pre-Workout
  /// (217,5 mg) mindestens 13,2 h vor dem Schlafen. Bei 5 h Halbwertszeit
  /// verbleiben rechnerisch 31 bis 35 mg; daraus 30 mg.
  static const toleranceMilligrams = 30;

  /// Bis 400 mg am Tag gelten für gesunde Erwachsene als unbedenklich
  /// (BfR-FAQ Koffein nach EFSA 2015); der Hinweis erscheint erst darüber.
  static const dailyLimitMilligrams = 400;
}

/// Grenzen und Schritte der Einstellungen; Spiegel der Profilregeln im
/// Backend.
abstract final class CaffeineLimits {
  static const minHalfLifeHours = 1.5;
  static const maxHalfLifeHours = 10.0;
  static const halfLifeStepHours = 0.5;
  static const minToleranceMilligrams = 0;
  static const maxToleranceMilligrams = 200;
  static const toleranceStepMilligrams = 5;

  /// 1,5 bis 10 h in Schritten von 0,5 h.
  static bool isValidHalfLife(double hours) {
    if (!hours.isFinite ||
        hours < minHalfLifeHours ||
        hours > maxHalfLifeHours) {
      return false;
    }
    final steps = hours / halfLifeStepHours;
    return (steps - steps.round()).abs() < 1e-9;
  }

  /// 0 bis 200 mg in Schritten von 5 mg.
  static bool isValidTolerance(int milligrams) =>
      milligrams >= minToleranceMilligrams &&
      milligrams <= maxToleranceMilligrams &&
      milligrams % toleranceStepMilligrams == 0;
}

/// Wirksame Einstellungen der Koffeinkurve, Standardwerte schon eingesetzt.
class CaffeineSettings {
  const CaffeineSettings({
    this.halfLifeHours = CaffeineDefaults.halfLifeHours,
    this.bedtime = CaffeineDefaults.bedtime,
    this.toleranceMilligrams = CaffeineDefaults.toleranceMilligrams,
  });

  final double halfLifeHours;
  final NutritionTime bedtime;
  final int toleranceMilligrams;

  @override
  bool operator ==(Object other) =>
      other is CaffeineSettings &&
      other.halfLifeHours == halfLifeHours &&
      other.bedtime == bedtime &&
      other.toleranceMilligrams == toleranceMilligrams;

  @override
  int get hashCode => Object.hash(halfLifeHours, bedtime, toleranceMilligrams);
}

/// Gespeicherte Koffein-Einstellungen im Profil; leer heißt Standard.
class CaffeineSettingsValues {
  const CaffeineSettingsValues({
    this.halfLifeHours,
    this.bedtime,
    this.toleranceMilligrams,
  });

  static const empty = CaffeineSettingsValues();

  final double? halfLifeHours;
  final NutritionTime? bedtime;
  final int? toleranceMilligrams;

  CaffeineSettings get effective => CaffeineSettings(
    halfLifeHours: halfLifeHours ?? CaffeineDefaults.halfLifeHours,
    bedtime: bedtime ?? CaffeineDefaults.bedtime,
    toleranceMilligrams:
        toleranceMilligrams ?? CaffeineDefaults.toleranceMilligrams,
  );

  @override
  bool operator ==(Object other) =>
      other is CaffeineSettingsValues &&
      other.halfLifeHours == halfLifeHours &&
      other.bedtime == bedtime &&
      other.toleranceMilligrams == toleranceMilligrams;

  @override
  int get hashCode => Object.hash(halfLifeHours, bedtime, toleranceMilligrams);
}
