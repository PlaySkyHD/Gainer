import '../nutrition/nutrition.dart' show isValidLocalDate;

/// Grenzen der Tagesaktivität laut Sync-Vertrag (`DailyActivityDay`).
abstract final class DailyActivityLimits {
  static const maxSteps = 200000;
  static const maxActiveEnergyKcal = 20000;

  static bool isValidSteps(int? value) =>
      value == null || (value >= 0 && value <= maxSteps);

  static bool isValidActiveEnergyKcal(int? value) =>
      value == null || (value >= 0 && value <= maxActiveEnergyKcal);

  /// Ganze Schritte; null bei fehlendem, ungültigem oder zu großem Wert.
  static int? steps(double? raw) => _whole(raw, maxSteps);

  /// Ganze kcal, kaufmännisch gerundet (halb von 0 weg); null bei fehlendem,
  /// ungültigem oder zu großem Wert.
  static int? activeEnergyKcal(double? raw) => _whole(raw, maxActiveEnergyKcal);

  static int? _whole(double? raw, int max) {
    if (raw == null || !raw.isFinite || raw < 0) return null;
    // `round()` rundet halbe Werte von 0 weg.
    final value = raw.round();
    return value <= max ? value : null;
  }
}

/// Schritte und aktive Energie eines lokalen Tages aus Apple Health. Null heißt
/// „keine Daten“, nie 0. Aktive Energie nutzt nur der Aktivitätsausgleich
/// (`activity-adjustment-v1`, wenn eingeschaltet); kein Rechner nutzt sie.
class DailyActivityDay {
  DailyActivityDay({
    required this.localDate,
    this.steps,
    this.activeEnergyKcal,
  }) {
    if (!isValidLocalDate(localDate)) {
      throw FormatException('Ungültiger Kalendertag.', localDate);
    }
    if (!DailyActivityLimits.isValidSteps(steps)) {
      throw FormatException('Ungültige Schritte.', steps);
    }
    if (!DailyActivityLimits.isValidActiveEnergyKcal(activeEnergyKcal)) {
      throw FormatException('Ungültige aktive Energie.', activeEnergyKcal);
    }
  }

  factory DailyActivityDay.fromJson(Map<String, dynamic> json) =>
      DailyActivityDay(
        localDate: json['localDate'] as String,
        steps: _wholeOrNull(json['steps']),
        activeEnergyKcal: _wholeOrNull(json['activeEnergyKcal']),
      );

  final String localDate;
  final int? steps;
  final int? activeEnergyKcal;

  bool get isEmpty => steps == null && activeEnergyKcal == null;

  /// Fachlicher Inhalt im Sync-Format; null-Werte bleiben als null stehen.
  Map<String, Object?> toJson() => {
    'localDate': localDate,
    'steps': steps,
    'activeEnergyKcal': activeEnergyKcal,
  };

  @override
  bool operator ==(Object other) =>
      other is DailyActivityDay &&
      other.localDate == localDate &&
      other.steps == steps &&
      other.activeEnergyKcal == activeEnergyKcal;

  @override
  int get hashCode => Object.hash(localDate, steps, activeEnergyKcal);

  @override
  String toString() =>
      'DailyActivityDay($localDate, steps: $steps, '
      'activeEnergyKcal: $activeEnergyKcal)';

  static int? _wholeOrNull(Object? value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num && value == value.roundToDouble()) return value.toInt();
    throw FormatException('Expected a whole number.', value);
  }
}
