import 'dart:math' as math;

import 'caffeine_settings.dart';
import 'nutrition.dart';

export 'caffeine_settings.dart';

/// Eine Koffeinaufnahme: absolute Wanduhr-Minute (Kalendertag × 1440 +
/// Minute des Tags, siehe [CaffeineTimeline.minuteOfDate]) und Menge in mg.
typedef CaffeineDose = ({int minute, double milligrams});

/// Ein Punkt einer Linie: absolute Minute und unrunde Menge in mg.
typedef CaffeineSample = ({int minute, double milligrams});

/// Geschätzte Restmenge Koffein über Kalendertage hinweg (#752). Dieselbe
/// Regel rechnet `Gainer.Core.Nutrition.CaffeineTimeline` im Backend; beide
/// prüft die Fixture `contracts/fixtures/caffeine-curve.json`.
///
/// Zur Minute t zählen alle Dosen mit t − 7 Tage ≤ tᵢ ≤ t:
/// A(t) = Σ dᵢ · 0,5^((t − tᵢ) / 60 / h). Die Hauptlinie M („Ohne weiteres
/// Koffein“) zählt nur Dosen bis [now], „Mit Geplantem“ P alle. Gerechnet
/// wird mit Wanduhrzeit ohne Sommerzeitkorrektur, wie die Uhrzeit der
/// Einträge selbst.
class CaffeineTimeline {
  CaffeineTimeline({
    required List<CaffeineDose> doses,
    required this.settings,
    required this.now,
  }) : _doses = List.unmodifiable(
         <CaffeineDose>[...doses]..sort((a, b) => a.minute.compareTo(b.minute)),
       );

  /// Zeitachse aus lokalen Tagen; Einträge ohne Koffeinwert zählen nicht,
  /// ohne Uhrzeit gilt die Standardzeit der Mahlzeit wie auf dem Server.
  /// [now] ist die lokale Uhrzeit.
  factory CaffeineTimeline.fromDays({
    required Iterable<NutritionDay> days,
    required CaffeineSettings settings,
    required DateTime now,
  }) => CaffeineTimeline(
    doses: [for (final day in days) ...dosesOf(day)],
    settings: settings,
    now: minuteOfMoment(now),
  );

  static const minutesPerDay = 1440;

  /// Rechenfenster: sieben Tage, inklusive.
  static const windowMinutes = 7 * minutesPerDay;

  final CaffeineSettings settings;

  /// Jetzt als absolute Minute.
  final int now;

  final List<CaffeineDose> _doses;

  /// Alle Dosen, nach Minute sortiert.
  List<CaffeineDose> get doses => _doses;

  /// Heutiger Kalendertag als Zahl (siehe [dayNumberOf]).
  int get today => now ~/ minutesPerDay;

  /// Dosen der Einträge eines Tags mit Koffeinwert.
  static List<CaffeineDose> dosesOf(NutritionDay day) {
    final start = minuteOfDate(day.localDate);
    return [
      for (final entry in day.entries)
        if (entry.totals.caffeineMilligrams case final milligrams?)
          (minute: start + _minuteOf(entry), milligrams: milligrams),
    ];
  }

  static int _minuteOf(NutritionEntry entry) {
    final time = entry.localTime ?? NutritionTime.defaultFor(entry.meal);
    return time.hour * 60 + time.minute;
  }

  /// Kalendertag „YYYY-MM-DD“ als Zahl: Tage seit dem 1.1.1970. Nur
  /// Abstände zählen, deshalb ist die Basis frei.
  static int dayNumberOf(String localDate) {
    final date = DateTime.parse(localDate);
    return _dayNumber(date.year, date.month, date.day);
  }

  static int _dayNumber(int year, int month, int day) =>
      DateTime.utc(year, month, day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;

  /// Kalendertag einer Tageszahl als „YYYY-MM-DD“.
  static String dateOfDayNumber(int dayNumber) {
    final date = DateTime.fromMillisecondsSinceEpoch(
      dayNumber * Duration.millisecondsPerDay,
      isUtc: true,
    );
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  /// 00:00 des Kalendertags als absolute Minute.
  static int minuteOfDate(String localDate) =>
      dayNumberOf(localDate) * minutesPerDay;

  /// Lokaler Zeitpunkt als absolute Minute (Wanduhr).
  static int minuteOfMoment(DateTime local) =>
      _dayNumber(local.year, local.month, local.day) * minutesPerDay +
      local.hour * 60 +
      local.minute;

  /// Tatsächliche Restmenge A(t) über alle Dosen im Fenster.
  double actualAt(int minute) => _sum(minute, through: minute);

  /// Hauptlinie M(t): nur Dosen bis jetzt.
  double mainAt(int minute) => _sum(minute, through: math.min(minute, now));

  /// „Mit Geplantem“ P(t): alle Dosen, auch nach jetzt.
  double withPlannedAt(int minute) => actualAt(minute);

  double _sum(int minute, {required int through}) {
    var total = 0.0;
    final halfLifeMinutes = settings.halfLifeHours * 60;
    final from = minute - windowMinutes;
    for (final dose in _doses) {
      if (dose.minute > through) break;
      if (dose.minute < from) continue;
      total +=
          dose.milligrams *
          math.pow(0.5, (minute - dose.minute) / halfLifeMinutes);
    }
    return total;
  }

  /// Es gibt eine Dose nach jetzt und spätestens zur Minute [minute].
  bool hasPlannedThrough(int minute) =>
      _doses.any((dose) => dose.minute > now && dose.minute <= minute);

  /// Tagessicht des Kalendertags [localDate].
  CaffeineCurve day(String localDate) =>
      CaffeineCurve._(this, dayNumberOf(localDate));

  /// Wert, wie die Kurve ihn zeichnet: unter 0,5 mg liegt sie sichtbar auf
  /// der Nulllinie (gerundet wären es 0 mg).
  static double plotted(double milligrams) => milligrams < 0.5 ? 0 : milligrams;

  /// Punkte von [from] bis [to] im Abstand von [step] Minuten, dazu jede
  /// Dose dazwischen mit der Minute davor, damit der Sprung genau dort
  /// liegt. [value] wählt die Linie (etwa [mainAt]).
  List<CaffeineSample> samples({
    required int from,
    required int to,
    required int step,
    required double Function(int minute) value,
  }) {
    final minutes = <int>{
      for (var m = from; m < to; m += step) m,
      to,
      for (final dose in _doses)
        if (dose.minute > from && dose.minute < to) ...[
          dose.minute - 1,
          dose.minute,
        ],
      if (now > from && now < to) now,
    }.toList()..sort();
    return [
      for (final minute in minutes) (minute: minute, milligrams: value(minute)),
    ];
  }
}

/// Koffein eines Kalendertags D (Tageswerte für Zeile, Sheet und Hinweise).
/// Minuten zählen ab 00:00 von D. Die Tageslinie ist bis heute die
/// Hauptlinie, an künftigen Tagen „Mit Geplantem“.
class CaffeineCurve {
  CaffeineCurve._(this.timeline, this.dayNumber)
    : _start = dayNumber * CaffeineTimeline.minutesPerDay;

  final CaffeineTimeline timeline;

  /// Kalendertag als Zahl (siehe [CaffeineTimeline.dayNumberOf]).
  final int dayNumber;
  final int _start;

  static const minutesPerDay = CaffeineTimeline.minutesPerDay;

  /// Abstand der Punkte im Diagramm (Tag).
  static const sampleStepMinutes = 10;

  CaffeineSettings get settings => timeline.settings;

  /// 00:00 des Tags als absolute Minute.
  int get startMinute => _start;

  /// Der Tag liegt nach dem heutigen; seine Tageslinie zählt Geplantes.
  bool get future => dayNumber > timeline.today;

  /// Der Tag liegt vor dem heutigen.
  bool get past => dayNumber < timeline.today;

  Iterable<CaffeineDose> get _ownDoses => timeline.doses.where(
    (dose) => dose.minute >= _start && dose.minute < _start + minutesPerDay,
  );

  /// Tageslinie zur absoluten Minute [minute].
  double lineAt(int minute) =>
      future ? timeline.withPlannedAt(minute) : timeline.mainAt(minute);

  /// Der Tag enthält Koffein, oder um 00:00 wirkt gerundet Restkoffein.
  bool get visible => _ownDoses.isNotEmpty || milligramsAt(0) > 0;

  /// Tagessumme aller Einträge des Tags in ganzen mg (0,5 aufgerundet).
  /// Erst auf Hundertstel, damit Gleitkommareste wie 400,4999… wie auf dem
  /// Server (decimal) als 400,5 zählen.
  int get dailyTotalMilligrams {
    final total = _ownDoses.fold<double>(
      0,
      (sum, dose) => sum + dose.milligrams,
    );
    return ((total * 100).round() / 100).round();
  }

  /// Schlafenszeit als Minute; vor 12:00 gilt sie als nach Mitternacht.
  int get bedtimeMinute {
    final bedtime = settings.bedtime;
    final minute = bedtime.hour * 60 + bedtime.minute;
    return bedtime.hour < 12 ? minute + minutesPerDay : minute;
  }

  /// Ende der Kurve: 24:00, bei Schlafenszeit nach Mitternacht eine Stunde
  /// nach ihr.
  int get endMinute => math.max(minutesPerDay, bedtimeMinute + 60);

  /// Tageslinie zur Minute [minute] ab 00:00 als Gleitkommazahl.
  double remainingAt(int minute) => lineAt(_start + minute);

  /// Tageslinie zur Minute [minute] in ganzen mg (0,5 aufgerundet).
  int milligramsAt(int minute) => remainingAt(minute).round();

  int get bedtimeMilligrams => milligramsAt(bedtimeMinute);

  /// Die gerundete Restmenge zur Schlafenszeit liegt über der Toleranz.
  bool get overTolerance => bedtimeMilligrams > settings.toleranceMilligrams;

  /// Die Tagessumme übersteigt den BfR/EFSA-Richtwert (genau 400 mg nicht).
  bool get overDailyLimit =>
      dailyTotalMilligrams > CaffeineDefaults.dailyLimitMilligrams;
}
