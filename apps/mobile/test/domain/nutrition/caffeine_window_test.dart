import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/nutrition/caffeine_curve.dart';
import 'package:gainer_mobile/domain/models/nutrition/caffeine_window.dart';

int _day(String date) => CaffeineTimeline.dayNumberOf(date);
String _date(int day) => CaffeineTimeline.dateOfDayNumber(day);
int _at(String date, int hour, [int minute = 0]) =>
    _day(date) * 1440 + hour * 60 + minute;

/// Ausschnitt des durchgehenden Koffeinverlaufs (#774).
void main() {
  const week = 7 * 1440;
  const month = 30 * 1440;

  test('Längen: Tag bis Kurvenende, Woche 7 × 24 h, Monat 30 × 24 h', () {
    expect(CaffeineWindow.lengthOf(CaffeineZoom.day, dayEndMinute: 1440), 1440);
    expect(CaffeineWindow.lengthOf(CaffeineZoom.day, dayEndMinute: 1500), 1500);
    expect(
      CaffeineWindow.lengthOf(CaffeineZoom.week, dayEndMinute: 1500),
      week,
    );
    expect(
      CaffeineWindow.lengthOf(CaffeineZoom.month, dayEndMinute: 1500),
      month,
    );
  });

  test('Mittagsregel: Beginn Do. 12:00 zählt Do.–Mi., 12:01 Fr.–Do.', () {
    final noon = CaffeineWindow(
      zoom: CaffeineZoom.week,
      start: _at('2026-12-03', 12),
      length: week,
    );
    expect(_date(noon.countedFirstDay), '2026-12-03');
    expect(_date(noon.countedLastDay), '2026-12-09');

    final later = noon.at(_at('2026-12-03', 12, 1));
    expect(_date(later.countedFirstDay), '2026-12-04');
    expect(_date(later.countedLastDay), '2026-12-10');

    final earlier = noon.at(_at('2026-12-03', 11, 59));
    expect(_date(earlier.countedFirstDay), '2026-12-03');
    final month30 = CaffeineWindow(
      zoom: CaffeineZoom.month,
      start: _at('2026-12-01', 0),
      length: month,
    );
    expect(month30.countedDayCount, 30);
    expect(_date(month30.countedLastDay), '2026-12-30');
  });

  test('Mitteltag: Tag in der Bildmitte', () {
    final day = CaffeineWindow(
      zoom: CaffeineZoom.day,
      start: _at('2026-12-07', 15),
      length: 1440,
    );
    expect(_date(day.middleDay), '2026-12-08');
    expect(_date(day.at(_at('2026-12-07', 11, 59)).middleDay), '2026-12-07');
  });

  test('beim gewählten Tag: Tag ab 00:00, Woche mit Mittag in der Mitte', () {
    final selected = _day('2026-12-09');
    expect(
      CaffeineWindow.atSelected(CaffeineZoom.day, selected, length: 1440).start,
      _at('2026-12-09', 0),
    );
    final centered = CaffeineWindow.atSelected(
      CaffeineZoom.week,
      selected,
      length: week,
    );
    expect(centered.start, _at('2026-12-06', 0));
    expect(centered.middle, _at('2026-12-09', 12));
    expect(centered.counts(selected), isTrue);
  });

  test('Clamp: zwischen den Grenzen; kurzer Verlauf endet rechts', () {
    final left = _at('2026-12-01', 0);
    final right = _at('2026-12-20', 0);
    final window = CaffeineWindow(
      zoom: CaffeineZoom.week,
      start: left - 1000,
      length: week,
    );
    expect(window.clamp(left, right).start, left);
    expect(window.at(right).clamp(left, right).start, right - week);
    expect(window.at(left + 77).clamp(left, right).start, left + 77);

    final shortRight = _at('2026-12-04', 0);
    expect(window.clamp(left, shortRight).start, shortRight - week);
    expect(window.minStart(left, shortRight), shortRight - week);
    expect(window.maxStart(left, shortRight), shortRight - week);
  });

  test('Zoom behält die Mitte; zu „Tag“ der sichtbare gewählte Tag', () {
    final selected = _day('2026-12-09');
    final day = CaffeineWindow.atSelected(
      CaffeineZoom.day,
      selected,
      length: 1440,
    );
    final toWeek = day.zoomTo(
      CaffeineZoom.week,
      length: week,
      selectedDay: selected,
    );
    expect(toWeek.middle, day.middle);
    expect(toWeek.length, week);

    // Woche ohne den gewählten Tag: zu „Tag“ mit derselben Mitte.
    final away = toWeek.shift(-1);
    final back = away.zoomTo(
      CaffeineZoom.day,
      length: 1440,
      selectedDay: selected,
    );
    expect(back.middle, away.middle);

    // Woche mit dem gewählten Tag: 00:00–24:00 des gewählten Tags.
    final shifted = toWeek.at(toWeek.start + 2 * 1440);
    expect(
      shifted.zoomTo(CaffeineZoom.day, length: 1440, selectedDay: selected),
      day,
    );
  });

  test('Schritt verschiebt um eine Länge', () {
    const window = CaffeineWindow(
      zoom: CaffeineZoom.month,
      start: 1000,
      length: month,
    );
    expect(window.shift(1).start, 1000 + month);
    expect(window.shift(-1).start, 1000 - month);
  });
}
