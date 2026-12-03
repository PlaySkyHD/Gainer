import 'dart:math' as math;

import 'body_tracking.dart';

/// Bewertung des Ziel-Fortschritts (`body-goal-progress-v1`).
enum BodyGoalPace {
  /// Tempo in Zielrichtung reicht (Halten: stabil oder zurück zum Ziel).
  onTrack,

  /// Richtung stimmt, aber zu langsam; ohne Zieldatum kaum Bewegung.
  tooSlow,

  /// Entfernt sich schneller als 0,25 % des Gewichts je Woche vom Ziel.
  wrongDirection,

  /// Zielgewicht erreicht oder überschritten.
  reached,

  /// Kein Gewicht in 30 Tagen oder unter 3 Messungen seit Zielbeginn.
  insufficientData,
}

/// Aktives Körperziel als Eingabe der Rechnung; Daten als `YYYY-MM-DD`.
typedef BodyGoalTarget = ({
  BodyGoalKind kind,
  double startWeightKg,
  double targetWeightKg,
  String startDate,
  String? targetDate,
});

/// Ein Gewicht eines Tages, wie es die Rechnung liest.
typedef BodyGoalWeight = ({String date, double weightKg});

/// Ein Messpunkt: Tag als Zahl, Datum wie geliefert, Gewicht in Hundertsteln.
typedef _Point = ({int day, String date, int weight});

/// Ziel-Fortschritt des aktiven Körperziels (R5 F.1): Rest bis zum Ziel,
/// geschaffter Anteil, Trend seit Zielbeginn und Bewertung.
///
/// Rechnet wie der Server (`BodyGoalProgressCalculator`) über die
/// gemeinsame Fixture `contracts/fixtures/body-goal-progress.json`: alle
/// Gewichte in ganzen Hundertsteln kg, jede Rechnung ganzzahlig, Rundung
/// halb weg von null. Dart-`int` und C#-`long` rechnen so gleich.
///
/// [current] und [rate] bündeln die Fixture-Felder `currentWeightKg` und
/// `currentDate` bzw. `trendKgPerWeek` und `requiredKgPerWeek`.
final class BodyGoalProgress {
  const BodyGoalProgress({
    required this.status,
    required this.current,
    this.remainingKg,
    this.offsetFromTargetKg,
    this.achievedPercent,
    this.rate = _noRate,
    required this.weighInDays,
  });

  static const algorithmVersion = 'body-goal-progress-v1';

  /// Fenster für das aktuelle Gewicht und den Trend: heute und 29 Tage davor.
  static const windowDays = 30;

  /// So viele Messpunkte seit Zielbeginn braucht der Trend.
  static const minWeighInDays = 3;

  static const _noRate = (trendKgPerWeek: null, requiredKgPerWeek: null);

  final BodyGoalPace status;

  /// Jüngstes Gewicht der letzten 30 Tage; null ohne Messung.
  final BodyGoalWeight? current;

  /// Rest bis zum Ziel (nur Aufbau und Abnehmen), nie negativ.
  final double? remainingKg;

  /// Abstand zum Haltegewicht mit Vorzeichen (nur Halten).
  final double? offsetFromTargetKg;

  /// Geschafft in Prozent, 0 bis 100 (nur Aufbau und Abnehmen).
  final int? achievedPercent;

  /// Trend seit Zielbeginn und nötige Rate (mit Zieldatum) in kg je Woche,
  /// beide mit Vorzeichen.
  final ({double? trendKgPerWeek, double? requiredKgPerWeek}) rate;

  /// Messpunkte seit Zielbeginn in den letzten 30 Tagen.
  final int weighInDays;

  /// Ohne aktives Ziel null. [today] ist der lokale Tag (`YYYY-MM-DD`).
  static BodyGoalProgress? evaluate({
    required BodyGoalTarget? goal,
    required Iterable<BodyGoalWeight> weights,
    required String today,
  }) {
    if (goal == null) return null;
    final now = _day(today);
    final windowFrom = now - (windowDays - 1);
    final recent = _points(weights, windowFrom, now);
    final trendFrom = math.max(windowFrom, _day(goal.startDate));
    final sinceStart = recent.where((point) => point.day >= trendFrom).toList();
    if (recent.isEmpty) {
      return BodyGoalProgress(
        status: BodyGoalPace.insufficientData,
        current: null,
        weighInDays: sinceStart.length,
      );
    }
    final latest = recent.last;
    final start = _hundredths(goal.startWeightKg);
    final target = _hundredths(goal.targetWeightKg);
    final input = (
      current: (date: latest.date, weightKg: latest.weight / 100),
      weight: latest.weight,
      trend: _trend(sinceStart),
      weighInDays: sinceStart.length,
    );
    if (goal.kind == BodyGoalKind.maintain || start == target) {
      return _maintain(input, target);
    }
    final targetDate = goal.targetDate;
    return _directional(
      input,
      start: start,
      target: target,
      daysLeft: targetDate == null ? null : _day(targetDate) - now,
    );
  }

  /// Halten: Abstand zum Ziel, Bewertung nur über den Trend.
  static BodyGoalProgress _maintain(_Input input, int target) {
    final c = input.weight;
    final t = input.trend;
    final offset = c - target;
    final BodyGoalPace status;
    if (t == null) {
      status = BodyGoalPace.insufficientData;
    } else if (400 * t.abs() <= c || (offset != 0 && t.sign == -offset.sign)) {
      // Höchstens 0,25 % des Gewichts je Woche, oder zurück zum Ziel.
      status = BodyGoalPace.onTrack;
    } else {
      status = BodyGoalPace.wrongDirection;
    }
    return BodyGoalProgress(
      status: status,
      current: input.current,
      offsetFromTargetKg: offset / 100,
      rate: (trendKgPerWeek: _kg(t), requiredKgPerWeek: null),
      weighInDays: input.weighInDays,
    );
  }

  /// Aufbau und Abnehmen: Rest, Anteil, nötige Rate und Bewertung.
  static BodyGoalProgress _directional(
    _Input input, {
    required int start,
    required int target,
    required int? daysLeft,
  }) {
    final c = input.weight;
    final direction = (target - start).sign;
    final total = (target - start) * direction;
    final rest = (target - c) * direction;
    final done = (c - start) * direction;
    // Python teilt abrundend, Dart schneidet ab; beide unterscheiden sich nur
    // für negative Werte, und die schneidet `max(0, …)` ab.
    final achieved = rest <= 0 ? 100 : math.max(0, 100 * done ~/ total);
    // Zieldatum heute oder vorbei: auf einen Tag gerechnet.
    final days = daysLeft == null || rest <= 0 ? null : math.max(daysLeft, 1);
    final required = days == null
        ? null
        : direction * _divideRounded(7 * rest, days);
    return BodyGoalProgress(
      status: _pace(rest: rest, input: input, direction: direction, days: days),
      current: input.current,
      remainingKg: math.max(rest, 0) / 100,
      achievedPercent: achieved,
      rate: (
        trendKgPerWeek: _kg(input.trend),
        requiredKgPerWeek: _kg(required),
      ),
      weighInDays: input.weighInDays,
    );
  }

  /// Bewertung von Aufbau und Abnehmen; [days] nur mit Zieldatum.
  static BodyGoalPace _pace({
    required int rest,
    required _Input input,
    required int direction,
    required int? days,
  }) {
    if (rest <= 0) return BodyGoalPace.reached;
    final t = input.trend;
    if (t == null) return BodyGoalPace.insufficientData;
    final c = input.weight;
    // Tempo in Zielrichtung, Hundertstel je Woche.
    final v = t * direction;
    if (400 * v < -c) return BodyGoalPace.wrongDirection;
    final bool onTrack;
    if (days == null) {
      onTrack = 400 * v >= c;
    } else if (1400 * rest >= days * c) {
      // Toleranz halbe nötige Rate: v ≥ R − R/2.
      onTrack = 2 * days * v >= 7 * rest;
    } else {
      // Toleranz 0,25 % des Gewichts je Woche: v ≥ R − c/400.
      onTrack = 400 * days * v >= 2800 * rest - days * c;
    }
    return onTrack ? BodyGoalPace.onTrack : BodyGoalPace.tooSlow;
  }

  /// Ein Wert je Tag (der höchste) in [from, to], Gewicht über null, nach
  /// Datum sortiert.
  static List<_Point> _points(
    Iterable<BodyGoalWeight> weights,
    int from,
    int to,
  ) {
    final best = <int, _Point>{};
    for (final entry in weights) {
      final day = _day(entry.date);
      if (day < from || day > to || entry.weightKg <= 0) continue;
      final point = (
        day: day,
        date: entry.date,
        weight: _hundredths(entry.weightKg),
      );
      final previous = best[day];
      if (previous == null || point.weight > previous.weight) {
        best[day] = point;
      }
    }
    return best.values.toList()..sort((a, b) => a.day.compareTo(b.day));
  }

  /// Steigung der Ausgleichsgeraden mal 7 in Hundertsteln kg je Woche; null
  /// unter [minWeighInDays] Messpunkten.
  static int? _trend(List<_Point> points) {
    final n = points.length;
    if (n < minWeighInDays) return null;
    final origin = points.first.day;
    var sumX = 0;
    var sumW = 0;
    var sumXX = 0;
    var sumXW = 0;
    for (final point in points) {
      final x = point.day - origin;
      sumX += x;
      sumW += point.weight;
      sumXX += x * x;
      sumXW += x * point.weight;
    }
    final numerator = n * sumXW - sumX * sumW;
    final denominator = n * sumXX - sumX * sumX;
    return _divideRounded(7 * numerator, denominator);
  }

  /// [p] / [q] für q > 0 auf eine ganze Zahl, halb weg von null.
  static int _divideRounded(int p, int q) =>
      p.sign * ((2 * p.abs() + q) ~/ (2 * q));

  /// Gewicht in ganzen Hundertsteln kg, halb weg von null.
  static int _hundredths(double kg) {
    final value = (kg.abs() * 100 + 1e-9).round();
    return kg < 0 ? -value : value;
  }

  static double? _kg(int? hundredths) =>
      hundredths == null ? null : hundredths / 100;

  /// Tag als fortlaufende Zahl, unabhängig von Zeitzone und Sommerzeit.
  static int _day(String date) {
    final parsed = DateTime.parse(date);
    return DateTime.utc(
          parsed.year,
          parsed.month,
          parsed.day,
        ).millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;
  }
}

/// Gemeinsame Eingaben der Hilfsmethoden: aktuelles Gewicht (auch in
/// Hundertsteln), Trend und Messpunkte seit Zielbeginn.
typedef _Input = ({
  BodyGoalWeight current,
  int weight,
  int? trend,
  int weighInDays,
});
