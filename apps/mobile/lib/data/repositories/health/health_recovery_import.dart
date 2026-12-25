import '../../../domain/models/health/daily_recovery.dart';
import '../../../domain/models/nutrition/nutrition.dart' show isValidLocalDate;
import '../../../domain/models/training/training_schedule.dart' show LocalDay;
import '../../services/platform/health_activity_platform.dart';

/// Tageswerte aus den rohen Proben, ein Eintrag je Tag mit mindestens einem
/// gültigen Wert:
///
/// - Schlaf: Zu Bett bis Aufgestanden der Nacht, wie im Check-in. Nächte, die
///   nur Gainer geschrieben hat, stammen aus einem Check-in und zählen nicht.
/// - Ruhepuls: die jüngste Probe des Tages; Apple ersetzt frühere Schätzungen
///   durch genauere.
/// - HRV: Mittel der SDNN-Proben, die ganz in der Nacht liegen. Tagsüber hängt
///   sie stark von Haltung und Belastung ab.
List<DailyRecoveryDay> recoveryDaysFrom(HealthRecoveryReading reading) {
  final nights = {
    for (final night in reading.nights)
      if (!night.fromGainer &&
          isValidLocalDate(night.localDate) &&
          night.wakeUtc.isAfter(night.bedtimeUtc))
        night.localDate: night,
  };
  final rates = <String, HealthRecoverySample>{};
  for (final sample in reading.restingHeartRates) {
    final day = LocalDay.of(sample.startUtc.toLocal()).toIso();
    final latest = rates[day];
    if (latest == null || sample.endUtc.isAfter(latest.endUtc)) {
      rates[day] = sample;
    }
  }
  final days = [
    for (final date in {...nights.keys, ...rates.keys})
      DailyRecoveryDay(
        localDate: date,
        sleepMinutes: _sleepMinutes(nights[date]),
        restingHeartRateBpm: DailyRecoveryLimits.whole(
          rates[date]?.value,
          DailyRecoveryLimits.restingHeartRateBpm,
        ),
        hrvSdnnMs: _nightHrv(nights[date], reading.heartRateVariabilities),
      ),
  ]..sort((a, b) => a.localDate.compareTo(b.localDate));
  return [
    for (final day in days)
      if (!day.isEmpty) day,
  ];
}

int? _sleepMinutes(HealthNight? night) => night == null
    ? null
    : DailyRecoveryLimits.whole(
        night.wakeUtc.difference(night.bedtimeUtc).inMinutes,
        DailyRecoveryLimits.sleepMinutes,
      );

int? _nightHrv(HealthNight? night, List<HealthRecoverySample> samples) {
  if (night == null) return null;
  final (low, high) = DailyRecoveryLimits.hrvSdnnMs;
  final values = [
    for (final sample in samples)
      if (!sample.startUtc.isBefore(night.bedtimeUtc) &&
          !sample.endUtc.isAfter(night.wakeUtc) &&
          sample.value >= low &&
          sample.value <= high)
        sample.value,
  ];
  if (values.isEmpty) return null;
  final sum = values.fold(0.0, (total, value) => total + value);
  return DailyRecoveryLimits.whole(
    sum / values.length,
    DailyRecoveryLimits.hrvSdnnMs,
  );
}
