import 'dart:math' as math;

import 'caffeine_curve.dart';

/// Kennzahlen zum Koffeinspiegel über eine Periode (#753). Dieselbe Regel
/// rechnet `Gainer.Core.Nutrition.CaffeineMetrics` im Backend; beide prüft
/// die Fixture `contracts/fixtures/caffeine-metrics.json`.
///
/// Es zählen nur Einträge bis jetzt (ohne Geplantes), im Intervall [S, E)
/// mit S = max(Periodenbeginn, 00:00 des frühesten Koffein-Tags) und
/// E = min(Periodenende, jetzt). Damit gilt A = Hauptlinie M.
class CaffeineMetrics {
  const CaffeineMetrics({
    required this.averageLevel,
    required this.nightsOverTolerance,
    required this.nightsCounted,
    required this.daysNeverZero,
    required this.daysCounted,
    required this.averageDailyTotalMilligrams,
    required this.daysWithCaffeine,
  });

  /// Unrunder Ø Koffeinspiegel in mg über [S, E).
  final double averageLevel;

  /// Nächte, deren gerundete Restmenge zur Schlafenszeit über der Toleranz
  /// liegt (gleich zählt nicht), von [nightsCounted].
  final int nightsOverTolerance;

  /// Periodentage ab S, deren Schlafenszeit schon vorbei ist.
  final int nightsCounted;

  /// Abgeschlossene Tage, an denen die gerundete Restmenge nie 0 mg ist,
  /// von [daysCounted].
  final int daysNeverZero;

  /// Abgeschlossene Periodentage ab S.
  final int daysCounted;

  /// Ø Tagessumme der Tage mit Koffein in ganzen mg; null ohne solche Tage.
  final int? averageDailyTotalMilligrams;

  /// Tage in [S, E) mit mindestens einem gezählten Eintrag.
  final int daysWithCaffeine;

  /// Ø Koffeinspiegel in ganzen mg (0,5 weg von null).
  int get averageLevelMilligrams => averageLevel.round();

  static const _minutesPerDay = CaffeineTimeline.minutesPerDay;

  /// Kennzahlen der Periode ab Tag [firstDay] mit [dayCount] Tagen; null,
  /// wenn es noch nie Koffein gab ([firstCaffeineDay] null) oder das
  /// Intervall leer ist. [timeline] muss die Dosen der 7 Tage vor S und
  /// bis jetzt enthalten.
  static CaffeineMetrics? compute({
    required CaffeineTimeline timeline,
    required int firstDay,
    required int dayCount,
    required int? firstCaffeineDay,
  }) {
    if (firstCaffeineDay == null) return null;
    final now = timeline.now;
    final start = math.max(firstDay, firstCaffeineDay) * _minutesPerDay;
    final end = math.min((firstDay + dayCount) * _minutesPerDay, now);
    if (end <= start) return null;
    final logged = [
      for (final dose in timeline.doses)
        if (dose.minute <= now) dose,
    ];
    final nights = _nights(timeline, start, firstDay + dayCount);
    final days = _daysNeverZero(timeline, logged, start, firstDay + dayCount);
    final totals = _dailyTotals(logged, start, end);
    return CaffeineMetrics(
      averageLevel: _integral(timeline, logged, start, end) / (end - start),
      nightsOverTolerance: nights.over,
      nightsCounted: nights.counted,
      daysNeverZero: days.over,
      daysCounted: days.counted,
      averageDailyTotalMilligrams: totals.isEmpty
          ? null
          : _averageTotal(totals.values),
      daysWithCaffeine: totals.length,
    );
  }

  /// ∫ A(t) dt über [start, end), exakt je Dose im Fenster.
  static double _integral(
    CaffeineTimeline timeline,
    List<CaffeineDose> logged,
    int start,
    int end,
  ) {
    final halfLife = timeline.settings.halfLifeHours * 60;
    var total = 0.0;
    for (final dose in logged) {
      final a = math.max(dose.minute, start);
      final b = math.min(dose.minute + CaffeineTimeline.windowMinutes, end);
      if (b <= a) continue;
      total +=
          dose.milligrams *
          (halfLife / math.ln2) *
          (math.pow(0.5, (a - dose.minute) / halfLife) -
              math.pow(0.5, (b - dose.minute) / halfLife));
    }
    return total;
  }

  /// Periodentage ab S bis vor [endDay], deren Schlafenszeit vorbei ist.
  static ({int over, int counted}) _nights(
    CaffeineTimeline timeline,
    int start,
    int endDay,
  ) {
    final settings = timeline.settings;
    final bedtime = settings.bedtime.hour * 60 + settings.bedtime.minute;
    final offset = settings.bedtime.hour < 12
        ? bedtime + _minutesPerDay
        : bedtime;
    var over = 0;
    var counted = 0;
    for (var day = start ~/ _minutesPerDay; day < endDay; day++) {
      final minute = day * _minutesPerDay + offset;
      if (minute > timeline.now) break;
      counted++;
      if (timeline.mainAt(minute).round() > settings.toleranceMilligrams) {
        over++;
      }
    }
    return (over: over, counted: counted);
  }

  /// Abgeschlossene Periodentage ab S bis vor [endDay] und davon die, an
  /// denen die gerundete Restmenge jede Minute über 0 mg liegt. Zwischen
  /// zwei Ereignissen (Dose, Fensteraustritt einer Dose) fällt die Linie,
  /// also liegt das Minimum an 23:59 oder in der Minute vor einem Ereignis.
  static ({int over, int counted}) _daysNeverZero(
    CaffeineTimeline timeline,
    List<CaffeineDose> logged,
    int start,
    int endDay,
  ) {
    final events = <int>{
      for (final dose in logged) ...[
        dose.minute,
        dose.minute + CaffeineTimeline.windowMinutes + 1,
      ],
    };
    var over = 0;
    var counted = 0;
    for (var day = start ~/ _minutesPerDay; day < endDay; day++) {
      final dayStart = day * _minutesPerDay;
      if (dayStart + _minutesPerDay > timeline.now) break;
      counted++;
      final candidates = [
        dayStart + _minutesPerDay - 1,
        for (final event in events)
          if (event > dayStart && event < dayStart + _minutesPerDay) event - 1,
      ];
      if (candidates.every((minute) => timeline.mainAt(minute).round() > 0)) {
        over++;
      }
    }
    return (over: over, counted: counted);
  }

  /// Exakte Tagessummen der gezählten Einträge in [start, end) je Tag.
  static Map<int, double> _dailyTotals(
    List<CaffeineDose> logged,
    int start,
    int end,
  ) {
    final totals = <int, double>{};
    for (final dose in logged) {
      if (dose.minute < start || dose.minute >= end) continue;
      final day = dose.minute ~/ _minutesPerDay;
      totals[day] = (totals[day] ?? 0) + dose.milligrams;
    }
    return totals;
  }

  /// Mittel der Tagessummen, erst auf Hundertstel, dann auf ganze mg, wie
  /// [CaffeineCurve.dailyTotalMilligrams]. Gerechnet wird in ganzen
  /// Hundertsteln (Einträge haben höchstens zwei Nachkommastellen), damit
  /// ein Mittel wie 101,495 wie auf dem Server (decimal) auf 101,50 und
  /// nicht durch Gleitkommareste auf 101,49 fällt.
  static int _averageTotal(Iterable<double> totals) {
    final cents = totals.fold<int>(
      0,
      (sum, total) => sum + (total * 100).round(),
    );
    final meanCents = (cents / totals.length).round();
    return (meanCents / 100).round();
  }
}
