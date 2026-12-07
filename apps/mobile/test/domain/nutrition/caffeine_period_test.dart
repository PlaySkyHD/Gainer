import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/nutrition/caffeine_curve.dart';
import 'package:gainer_mobile/domain/models/nutrition/caffeine_period.dart';

int _day(String date) => CaffeineTimeline.dayNumberOf(date);
String _date(int day) => CaffeineTimeline.dateOfDayNumber(day);

/// Perioden des Koffeinverlaufs (#752): Tag, Woche Mo–So, Kalendermonat.
void main() {
  final wednesday = _day('2026-12-09');

  test('Tag endet am Kurvenende, Woche und Monat um 00:00 danach', () {
    final day = CaffeinePeriod.containing(CaffeineZoom.day, wednesday);
    expect(day.endMinute(1500) - day.startMinute, 1500);

    final week = CaffeinePeriod.containing(CaffeineZoom.week, wednesday);
    expect(_date(week.firstDay), '2026-12-07');
    expect(_date(week.lastDay), '2026-12-13');
    expect(week.endMinute(1500) - week.startMinute, 7 * 1440);

    final month = CaffeinePeriod.containing(CaffeineZoom.month, wednesday);
    expect(_date(month.firstDay), '2026-12-01');
    expect(_date(month.lastDay), '2026-12-31');
  });

  test('Sonntag gehört zur Woche ab dem Montag davor', () {
    final week = CaffeinePeriod.containing(
      CaffeineZoom.week,
      _day('2026-12-13'),
    );
    expect(_date(week.firstDay), '2026-12-07');
  });

  test('Verschieben und Seitenabstand', () {
    final month = CaffeinePeriod.containing(CaffeineZoom.month, wednesday);
    final february = month.shift(2);
    expect(_date(february.firstDay), '2027-02-01');
    expect(february.dayCount, 28);
    expect(february.offsetFrom(month), 2);
    expect(month.shift(-12).offsetFrom(month), -12);

    final week = CaffeinePeriod.containing(CaffeineZoom.week, wednesday);
    expect(week.shift(-3).offsetFrom(week), -3);
    expect(_date(week.shift(1).firstDay), '2026-12-14');

    final day = CaffeinePeriod.containing(CaffeineZoom.day, wednesday);
    expect(day.shift(-1).offsetFrom(day), -1);
  });

  test('Zoomwechsel nimmt die Mitte, zu „Tag“ den gewählten Tag', () {
    final month = CaffeinePeriod.containing(CaffeineZoom.month, wednesday);
    final week = month.zoomTo(CaffeineZoom.week, selectedDay: wednesday);
    // Mitte des Dezembers ist der 16.
    expect(_date(week.firstDay), '2026-12-14');

    final toDay = week.zoomTo(
      CaffeineZoom.day,
      selectedDay: _day('2026-12-15'),
    );
    expect(_date(toDay.firstDay), '2026-12-15');

    final otherWeek = week.zoomTo(CaffeineZoom.day, selectedDay: wednesday);
    // Der gewählte Tag liegt nicht in dieser Woche: Mitte (Donnerstag).
    expect(_date(otherWeek.firstDay), '2026-12-17');

    final up = week.zoomTo(CaffeineZoom.month, selectedDay: wednesday);
    expect(_date(up.firstDay), '2026-12-01');
  });

  test('Wochen über den Jahreswechsel', () {
    final week = CaffeinePeriod.containing(
      CaffeineZoom.week,
      _day('2027-01-01'),
    );
    expect(_date(week.firstDay), '2026-12-28');
    expect(week.containsDay(_day('2027-01-03')), isTrue);
    expect(week.containsDay(_day('2027-01-04')), isFalse);
  });
}
