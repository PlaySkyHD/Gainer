import 'caffeine_curve.dart';

/// Zoomstufen des Koffeinverlaufs, von fein nach grob.
enum CaffeineZoom { day, week, month }

/// Sichtbarer Ausschnitt des durchgehenden Koffeinverlaufs (#774):
/// `[start, start + length)` in absoluten Minuten
/// ([CaffeineTimeline], Tag × 1440 + Minute). Die Länge bleibt je Zoomstufe
/// gleich: ein Tag bis zum Kurvenende des gewählten Tags, sieben bzw.
/// dreißig Tage.
class CaffeineWindow {
  const CaffeineWindow({
    required this.zoom,
    required this.start,
    required this.length,
  });

  /// Ausschnitt beim gewählten Tag [selectedDay]: in „Tag“ ab dessen
  /// 00:00, in Woche und Monat mit dessen Mittag in der Mitte.
  factory CaffeineWindow.atSelected(
    CaffeineZoom zoom,
    int selectedDay, {
    required int length,
  }) => CaffeineWindow(
    zoom: zoom,
    start: zoom == CaffeineZoom.day
        ? selectedDay * _day
        : selectedDay * _day + _noon - length ~/ 2,
    length: length,
  );

  static const _day = CaffeineTimeline.minutesPerDay;
  static const _noon = _day ~/ 2;

  /// Länge eines Ausschnitts der Stufe [zoom]; [dayEndMinute] ist das
  /// Kurvenende des gewählten Tags ([CaffeineCurve.endMinute]).
  static int lengthOf(CaffeineZoom zoom, {required int dayEndMinute}) =>
      switch (zoom) {
        CaffeineZoom.day => dayEndMinute,
        CaffeineZoom.week => 7 * _day,
        CaffeineZoom.month => 30 * _day,
      };

  final CaffeineZoom zoom;

  /// Erste sichtbare Minute.
  final int start;

  /// Länge in Minuten.
  final int length;

  /// Minute direkt nach dem Ausschnitt.
  int get end => start + length;

  /// Mitte als absolute Minute.
  int get middle => start + length ~/ 2;

  /// Tag in der Mitte des Ausschnitts (Titel in „Tag“).
  int get middleDay => (middle / _day).floor();

  /// Erster gezählter Tag: Ein Tag zählt, wenn sein Mittag (12:00) im
  /// Ausschnitt liegt.
  int get countedFirstDay => ((start - _noon) / _day).ceil();

  /// Anzahl gezählter Tage: 7 in der Woche, 30 im Monat, sonst 1.
  int get countedDayCount => switch (zoom) {
    CaffeineZoom.day => 1,
    CaffeineZoom.week => 7,
    CaffeineZoom.month => 30,
  };

  /// Letzter gezählter Tag.
  int get countedLastDay => countedFirstDay + countedDayCount - 1;

  /// Der Tag [day] gehört zu den gezählten Tagen.
  bool counts(int day) => day >= countedFirstDay && day <= countedLastDay;

  /// Der Ausschnitt zeigt einen Teil des Tags [day].
  bool shows(int day) => start < (day + 1) * _day && end > day * _day;

  /// Derselbe Ausschnitt ab [start].
  CaffeineWindow at(int start) =>
      CaffeineWindow(zoom: zoom, start: start, length: length);

  /// Kleinster erlaubter Beginn zwischen den Verlaufsgrenzen [left] und
  /// [right]; ist der Verlauf kürzer als der Ausschnitt, endet dieser an
  /// [right].
  int minStart(int left, int right) =>
      right - left < length ? right - length : left;

  /// Größter erlaubter Beginn.
  int maxStart(int left, int right) => right - length;

  /// Auf die erlaubten Startwerte begrenzt.
  CaffeineWindow clamp(int left, int right) =>
      at(start.clamp(minStart(left, right), maxStart(left, right)));

  /// Um [count] Längen verschoben (negativ: zurück).
  CaffeineWindow shift(int count) => at(start + count * length);

  /// Ausschnitt der Stufe [target] mit Länge [length] und derselben Mitte;
  /// beim Wechsel zu „Tag“ der gewählte Tag [selectedDay], wenn dieser
  /// Ausschnitt ihn zeigt. Ohne Begrenzung.
  CaffeineWindow zoomTo(
    CaffeineZoom target, {
    required int length,
    required int selectedDay,
  }) {
    if (target == CaffeineZoom.day && shows(selectedDay)) {
      return CaffeineWindow.atSelected(target, selectedDay, length: length);
    }
    return CaffeineWindow(
      zoom: target,
      start: middle - length ~/ 2,
      length: length,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CaffeineWindow &&
      other.zoom == zoom &&
      other.start == start &&
      other.length == length;

  @override
  int get hashCode => Object.hash(zoom, start, length);

  @override
  String toString() => 'CaffeineWindow(${zoom.name}, $start, $length)';
}
