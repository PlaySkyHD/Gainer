import 'dart:math' as math;

import 'caffeine_settings.dart';
import 'nutrition.dart';

export 'caffeine_settings.dart';

/// Eine Koffeinaufnahme: Minute ab 00:00 des gewählten Tags (Vortag negativ)
/// und Menge in mg.
typedef CaffeineIntake = ({int minute, double milligrams});

/// Geschätzte Restmenge Koffein über den gewählten Tag (D4). Dieselbe Formel
/// rechnet `Gainer.Core.Nutrition.CaffeineCurve` im Backend; beide prüft die
/// Fixture `contracts/fixtures/caffeine-curve.json`.
///
/// Restmenge(t) = Σ dᵢ · 0,5^((t − tᵢ) / 60 / h) über alle Aufnahmen mit
/// tᵢ ≤ t. Gerechnet wird mit Wanduhrzeit ohne Sommerzeitkorrektur, wie die
/// Uhrzeit der Einträge selbst.
class CaffeineCurve {
  CaffeineCurve({
    required List<CaffeineIntake> day,
    required List<CaffeineIntake> previousDay,
    required this.settings,
  }) : _intakes = List.unmodifiable([
         ...day,
         for (final intake in previousDay)
           (
             minute: intake.minute - minutesPerDay,
             milligrams: intake.milligrams,
           ),
       ]),
       _dailyTotal = day.fold<double>(0, (sum, item) => sum + item.milligrams),
       visible = day.isNotEmpty || previousDay.isNotEmpty;

  /// Kurve aus den Einträgen des Tags und des Vortags; Einträge ohne
  /// Koffeinwert zählen nicht. Ohne Uhrzeit gilt die Standardzeit der
  /// Mahlzeit, wie auf dem Server.
  factory CaffeineCurve.fromEntries({
    required List<NutritionEntry> day,
    required List<NutritionEntry> previousDay,
    required CaffeineSettings settings,
  }) => CaffeineCurve(
    day: intakesOf(day),
    previousDay: intakesOf(previousDay),
    settings: settings,
  );

  static const minutesPerDay = 1440;

  /// Abstand der Punkte im Diagramm.
  static const sampleStepMinutes = 10;

  final CaffeineSettings settings;
  final List<CaffeineIntake> _intakes;
  final double _dailyTotal;

  /// Der Tag oder der Vortag enthält mindestens einen Eintrag mit Koffein.
  final bool visible;

  /// Aufnahmen der Einträge mit Koffeinwert, Minute ab 00:00 ihres Tags.
  static List<CaffeineIntake> intakesOf(List<NutritionEntry> entries) => [
    for (final entry in entries)
      if (entry.totals.caffeineMilligrams case final milligrams?)
        (minute: _minuteOf(entry), milligrams: milligrams),
  ];

  static int _minuteOf(NutritionEntry entry) {
    final time = entry.localTime ?? NutritionTime.defaultFor(entry.meal);
    return time.hour * 60 + time.minute;
  }

  /// Tagessumme nur des gewählten Tags in ganzen mg (0,5 aufgerundet). Erst
  /// auf Hundertstel, damit Gleitkommareste wie 400,4999… wie auf dem Server
  /// (decimal) als 400,5 zählen.
  int get dailyTotalMilligrams => ((_dailyTotal * 100).round() / 100).round();

  /// Schlafenszeit als Minute; vor 12:00 gilt sie als nach Mitternacht.
  int get bedtimeMinute {
    final bedtime = settings.bedtime;
    final minute = bedtime.hour * 60 + bedtime.minute;
    return bedtime.hour < 12 ? minute + minutesPerDay : minute;
  }

  /// Ende der Kurve: 24:00, bei Schlafenszeit nach Mitternacht eine Stunde
  /// nach ihr.
  int get endMinute => math.max(minutesPerDay, bedtimeMinute + 60);

  /// Restmenge zur Minute [minute] als Gleitkommazahl.
  double remainingAt(int minute) {
    var total = 0.0;
    final halfLifeMinutes = settings.halfLifeHours * 60;
    for (final intake in _intakes) {
      if (intake.minute > minute) continue;
      total +=
          intake.milligrams *
          math.pow(0.5, (minute - intake.minute) / halfLifeMinutes);
    }
    return total;
  }

  /// Restmenge zur Minute [minute] in ganzen mg (0,5 aufgerundet).
  int milligramsAt(int minute) => remainingAt(minute).round();

  int get bedtimeMilligrams => milligramsAt(bedtimeMinute);

  /// Die gerundete Restmenge zur Schlafenszeit liegt über der Toleranz.
  bool get overTolerance => bedtimeMilligrams > settings.toleranceMilligrams;

  /// Die Tagessumme übersteigt den BfR/EFSA-Richtwert (genau 400 mg nicht).
  bool get overDailyLimit =>
      dailyTotalMilligrams > CaffeineDefaults.dailyLimitMilligrams;

  /// Punkte von 00:00 bis [endMinute] im Abstand von [sampleStepMinutes],
  /// dazu jede Aufnahme des Tags, damit der Sprung genau dort beginnt.
  List<({int minute, double milligrams})> samples() {
    final minutes = <int>{
      for (var m = 0; m < endMinute; m += sampleStepMinutes) m,
      endMinute,
      for (final intake in _intakes)
        if (intake.minute > 0 && intake.minute < endMinute) ...[
          intake.minute - 1,
          intake.minute,
        ],
    }.toList()..sort();
    return [
      for (final minute in minutes)
        (minute: minute, milligrams: remainingAt(minute)),
    ];
  }
}
