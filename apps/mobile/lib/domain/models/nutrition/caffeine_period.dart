import 'caffeine_curve.dart';

/// Zoomstufen des Koffeinverlaufs, von fein nach grob.
enum CaffeineZoom { day, week, month }

/// Eine Seite des Koffeinverlaufs (#752): ein Kalendertag (00:00 bis zum
/// Kurvenende), eine Woche Montag bis Sonntag oder ein Kalendermonat.
/// Tage sind Tageszahlen nach [CaffeineTimeline.dayNumberOf].
class CaffeinePeriod {
  const CaffeinePeriod._(this.zoom, this.firstDay, this.dayCount);

  /// Die Periode der Stufe [zoom], die den Tag [dayNumber] enthält.
  factory CaffeinePeriod.containing(CaffeineZoom zoom, int dayNumber) {
    switch (zoom) {
      case CaffeineZoom.day:
        return CaffeinePeriod._(zoom, dayNumber, 1);
      case CaffeineZoom.week:
        final weekday = _date(dayNumber).weekday;
        return CaffeinePeriod._(zoom, dayNumber - (weekday - 1), 7);
      case CaffeineZoom.month:
        final date = _date(dayNumber);
        return _month(date.year, date.month);
    }
  }

  static CaffeinePeriod _month(int year, int month) {
    final first = _number(DateTime.utc(year, month));
    final next = _number(DateTime.utc(year, month + 1));
    return CaffeinePeriod._(CaffeineZoom.month, first, next - first);
  }

  final CaffeineZoom zoom;

  /// Erster Tag der Periode.
  final int firstDay;

  /// Anzahl Kalendertage.
  final int dayCount;

  /// Letzter Tag der Periode.
  int get lastDay => firstDay + dayCount - 1;

  /// Erster Tag als Datum (UTC-Mitternacht, nur für Kalenderfelder).
  DateTime get firstDate => _date(firstDay);

  /// Letzter Tag als Datum (UTC-Mitternacht, nur für Kalenderfelder).
  DateTime get lastDate => _date(lastDay);

  /// Beginn als absolute Minute.
  int get startMinute => firstDay * CaffeineTimeline.minutesPerDay;

  /// Ende als absolute Minute; ein Tag endet am Kurvenende [dayEndMinute]
  /// (24:00 oder Schlafenszeit + 1 h), Woche und Monat um 00:00 danach.
  int endMinute(int dayEndMinute) => switch (zoom) {
    CaffeineZoom.day => startMinute + dayEndMinute,
    _ => (lastDay + 1) * CaffeineTimeline.minutesPerDay,
  };

  bool containsDay(int dayNumber) =>
      dayNumber >= firstDay && dayNumber <= lastDay;

  /// Die Periode [count] Seiten weiter (negativ: zurück).
  CaffeinePeriod shift(int count) => switch (zoom) {
    CaffeineZoom.day => CaffeinePeriod._(zoom, firstDay + count, 1),
    CaffeineZoom.week => CaffeinePeriod._(zoom, firstDay + 7 * count, 7),
    CaffeineZoom.month => _month(firstDate.year, firstDate.month + count),
  };

  /// Seitenabstand von [anchor] (derselben Stufe) zu dieser Periode.
  int offsetFrom(CaffeinePeriod anchor) => switch (zoom) {
    CaffeineZoom.day => firstDay - anchor.firstDay,
    CaffeineZoom.week => (firstDay - anchor.firstDay) ~/ 7,
    CaffeineZoom.month =>
      (firstDate.year - anchor.firstDate.year) * 12 +
          firstDate.month -
          anchor.firstDate.month,
  };

  /// Tag in der Mitte der Periode, für den Wechsel der Zoomstufe.
  int get middleDay => firstDay + (dayCount - 1) ~/ 2;

  /// Periode der Stufe [target], in die diese beim Zoomen wechselt: die mit
  /// der Mitte dieser Periode; beim Wechsel zu „Tag“ der gewählte Tag
  /// [selectedDay], wenn er in dieser Periode liegt.
  CaffeinePeriod zoomTo(CaffeineZoom target, {required int selectedDay}) {
    final day = target == CaffeineZoom.day && containsDay(selectedDay)
        ? selectedDay
        : middleDay;
    return CaffeinePeriod.containing(target, day);
  }

  @override
  bool operator ==(Object other) =>
      other is CaffeinePeriod &&
      other.zoom == zoom &&
      other.firstDay == firstDay;

  @override
  int get hashCode => Object.hash(zoom, firstDay);

  @override
  String toString() =>
      'CaffeinePeriod(${zoom.name}, '
      '${CaffeineTimeline.dateOfDayNumber(firstDay)})';

  static DateTime _date(int dayNumber) => DateTime.fromMillisecondsSinceEpoch(
    dayNumber * Duration.millisecondsPerDay,
    isUtc: true,
  );

  static int _number(DateTime utc) =>
      utc.millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
}
