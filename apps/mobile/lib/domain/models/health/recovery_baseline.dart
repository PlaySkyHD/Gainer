import '../body/body_tracking.dart' show DailyCheckIn;
import '../training/training_schedule.dart' show LocalDay;
import 'daily_recovery.dart';

/// So viele Tage vor dem Tag zählen für den eigenen Schnitt.
const recoveryWindowDays = 28;

/// So viele Werte braucht der Schnitt mindestens.
const recoveryMinimumDays = 14;

const _minimumSleepDistanceMinutes = 30;
const _minimumHeartRateDistanceBpm = 3;
const _minimumHrvDistanceDivisor = 10;

enum RecoveryStatus {
  noValue,

  /// Weniger als [recoveryMinimumDays] frühere Werte.
  insufficientData,
  withinUsual,
  aboveAverage,
  belowAverage,
}

/// Ein Wert gegen den eigenen Schnitt. [average] ist auf ganze Einheiten
/// gerundet, [difference] ist der Wert minus diesen Schnitt; beide sind ohne
/// genug Tage null.
class RecoveryComparison {
  const RecoveryComparison({
    required this.observedDays,
    required this.status,
    this.value,
    this.average,
    this.difference,
  });

  final int? value;
  final int? average;
  final int? difference;
  final int observedDays;
  final RecoveryStatus status;

  /// Ob es heute oder in den Tagen davor überhaupt einen Wert gab.
  bool get hasData => value != null || observedDays > 0;
}

/// Die drei Vergleiche eines Tages, bewusst ohne gemeinsamen Wert.
///
/// Rechnet wie `RecoveryBaseline` auf dem Server
/// (contracts/fixtures/recovery-baseline.json): auffällig ab einer
/// Stichproben-Standardabweichung und einem Mindestabstand, alles in ganzen
/// Zahlen, damit beide Seiten gleich entscheiden.
class RecoveryAssessment {
  const RecoveryAssessment({
    required this.sleep,
    required this.restingHeartRate,
    required this.hrvSdnn,
    this.sleepFromCheckIn = false,
  });

  /// Vergleich für [day]. Beim Schlaf gewinnt der Check-in; Ruhepuls und HRV
  /// kommen nur aus Apple Health, weil der Check-in die Messmethode nicht nennt.
  factory RecoveryAssessment.of(
    LocalDay day, {
    required Iterable<DailyCheckIn> checkIns,
    required Iterable<DailyRecoveryDay> recoveryDays,
  }) {
    final today = day.toIso();
    final first = day.addDays(-recoveryWindowDays).toIso();
    bool counts(String date) =>
        date.compareTo(first) >= 0 && date.compareTo(today) <= 0;
    final imported = {
      for (final item in recoveryDays)
        if (counts(item.localDate)) item.localDate: item,
    };
    final entered = {
      for (final item in checkIns)
        if (counts(item.localDate)) item.localDate: ?item.sleepMinutes,
    };
    final sleep = {
      for (final item in imported.values) item.localDate: ?item.sleepMinutes,
      ...entered,
    };
    return RecoveryAssessment(
      sleep: _compare(
        today,
        sleep,
        (distance, _, count) =>
            distance >= _minimumSleepDistanceMinutes * count,
      ),
      restingHeartRate: _compare(
        today,
        {
          for (final item in imported.values)
            item.localDate: ?item.restingHeartRateBpm,
        },
        (distance, _, count) =>
            distance >= _minimumHeartRateDistanceBpm * count,
      ),
      hrvSdnn: _compare(today, {
        for (final item in imported.values) item.localDate: ?item.hrvSdnnMs,
      }, (distance, sum, _) => _minimumHrvDistanceDivisor * distance >= sum),
      sleepFromCheckIn: entered.containsKey(today),
    );
  }

  final RecoveryComparison sleep;
  final RecoveryComparison restingHeartRate;
  final RecoveryComparison hrvSdnn;
  final bool sleepFromCheckIn;

  /// Ruhepuls und HRV am selben Tag beide auffällig schlechter.
  bool get heartRateAndHrvWorse =>
      restingHeartRate.status == RecoveryStatus.aboveAverage &&
      hrvSdnn.status == RecoveryStatus.belowAverage;

  /// [farEnough] prüft den Mindestabstand aus |n·x − Summe|, Summe und n.
  static RecoveryComparison _compare(
    String today,
    Map<String, int> values,
    bool Function(int distance, int sum, int count) farEnough,
  ) {
    final value = values[today];
    final earlier = [
      for (final entry in values.entries)
        if (entry.key != today) entry.value,
    ];
    final count = earlier.length;
    if (count < recoveryMinimumDays) {
      return RecoveryComparison(
        value: value,
        observedDays: count,
        status: value == null
            ? RecoveryStatus.noValue
            : RecoveryStatus.insufficientData,
      );
    }
    final sum = earlier.fold(0, (total, item) => total + item);
    final average = (2 * sum + count) ~/ (2 * count);
    if (value == null) {
      return RecoveryComparison(
        average: average,
        observedDays: count,
        status: RecoveryStatus.noValue,
      );
    }
    // Abstand = n·x − Summe; eine Standardabweichung der Stichprobe heißt
    // Abstand² · (n − 1) ≥ n · (n · Quadratsumme − Summe²).
    final distance = count * value - sum;
    final squares = earlier.fold(0, (total, item) => total + item * item);
    final standsOut =
        distance * distance * (count - 1) >=
            count * (count * squares - sum * sum) &&
        farEnough(distance.abs(), sum, count);
    return RecoveryComparison(
      value: value,
      average: average,
      difference: value - average,
      observedDays: count,
      status: _status(distance, standsOut: standsOut),
    );
  }

  static RecoveryStatus _status(int distance, {required bool standsOut}) {
    if (!standsOut) return RecoveryStatus.withinUsual;
    return distance > 0
        ? RecoveryStatus.aboveAverage
        : RecoveryStatus.belowAverage;
  }
}
