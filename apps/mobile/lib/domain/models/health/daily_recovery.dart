import '../nutrition/nutrition.dart' show isValidLocalDate;

/// Grenzen der Erholungswerte laut Sync-Vertrag (`DailyRecoveryDay`).
abstract final class DailyRecoveryLimits {
  static const (int, int) sleepMinutes = (1, 1440);
  static const (int, int) restingHeartRateBpm = (25, 150);
  static const (int, int) hrvSdnnMs = (1, 300);

  /// Ganzer Wert innerhalb von [limits], halbe Werte aufgerundet; sonst null.
  static int? whole(num? raw, (int, int) limits) {
    if (raw == null || !raw.isFinite) return null;
    final value = raw.round();
    return isValid(value, limits) ? value : null;
  }

  static bool isValid(int? value, (int, int) limits) =>
      value == null || (value >= limits.$1 && value <= limits.$2);
}

/// Erholungswerte eines lokalen Tages aus Apple Health. Null heißt „keine
/// Daten“, nie 0. Check-ins und geführte Messungen stehen nie hier:
/// [hrvSdnnMs] ist SDNN der Apple Watch im Schlaf, nicht RMSSD vom Gurt.
class DailyRecoveryDay {
  DailyRecoveryDay({
    required this.localDate,
    this.sleepMinutes,
    this.restingHeartRateBpm,
    this.hrvSdnnMs,
  }) {
    if (!isValidLocalDate(localDate)) {
      throw FormatException('Ungültiger Kalendertag.', localDate);
    }
    if (!DailyRecoveryLimits.isValid(
          sleepMinutes,
          DailyRecoveryLimits.sleepMinutes,
        ) ||
        !DailyRecoveryLimits.isValid(
          restingHeartRateBpm,
          DailyRecoveryLimits.restingHeartRateBpm,
        ) ||
        !DailyRecoveryLimits.isValid(
          hrvSdnnMs,
          DailyRecoveryLimits.hrvSdnnMs,
        )) {
      throw const FormatException('Ungültiger Erholungswert.');
    }
  }

  factory DailyRecoveryDay.fromJson(Map<String, dynamic> json) =>
      DailyRecoveryDay(
        localDate: json['localDate'] as String,
        sleepMinutes: (json['sleepMinutes'] as num?)?.toInt(),
        restingHeartRateBpm: (json['restingHeartRateBpm'] as num?)?.toInt(),
        hrvSdnnMs: (json['hrvSdnnMs'] as num?)?.toInt(),
      );

  final String localDate;

  /// Zu Bett bis Aufgestanden der Nacht vor dem Tag, wie im Check-in.
  final int? sleepMinutes;
  final int? restingHeartRateBpm;
  final int? hrvSdnnMs;

  bool get isEmpty =>
      sleepMinutes == null && restingHeartRateBpm == null && hrvSdnnMs == null;

  /// Fachlicher Inhalt im Sync-Format; null-Werte bleiben als null stehen.
  Map<String, Object?> toJson() => {
    'localDate': localDate,
    'sleepMinutes': sleepMinutes,
    'restingHeartRateBpm': restingHeartRateBpm,
    'hrvSdnnMs': hrvSdnnMs,
  };

  @override
  bool operator ==(Object other) =>
      other is DailyRecoveryDay &&
      other.localDate == localDate &&
      other.sleepMinutes == sleepMinutes &&
      other.restingHeartRateBpm == restingHeartRateBpm &&
      other.hrvSdnnMs == hrvSdnnMs;

  @override
  int get hashCode =>
      Object.hash(localDate, sleepMinutes, restingHeartRateBpm, hrvSdnnMs);
}
