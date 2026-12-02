import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/german_date_time.dart';
import 'package:gainer_mobile/ui/features/training/rest_timer_format.dart';

void main() {
  // Dienstag, 1. Dezember 2026, 9:41 Uhr. Jeder Test gibt „heute“ vor, damit
  // die Jahresregel nicht vom Datum des Testlaufs abhängt.
  final today = DateTime(2026, 12, 1, 9, 41);

  group('Datum ohne Wochentag', () {
    test('zeigt Tag und kurzen Monat ohne Jahr im laufenden Jahr', () {
      expect(formatGermanDate(DateTime(2026, 12, 1), today: today), '1. Dez.');
      expect(formatGermanDate(DateTime(2026, 3, 7), today: today), '7. März');
      expect(
        formatGermanDate(DateTime(2026, 9, 30), today: today),
        '30. Sept.',
      );
    });

    test('nennt das Jahr außerhalb des laufenden Jahres', () {
      expect(
        formatGermanDate(DateTime(2025, 12, 1), today: today),
        '1. Dez. 2025',
      );
    });
  });

  group('Datum mit Wochentag', () {
    test('zeigt Wochentag mit Punkt und Komma vor dem Datum', () {
      expect(
        formatGermanWeekdayDate(DateTime(2026, 12, 3), today: today),
        'Do., 3. Dez.',
      );
      expect(
        formatGermanWeekdayDate(DateTime(2026, 11, 22, 18), today: today),
        'So., 22. Nov.',
      );
    });

    test('nennt das Jahr außerhalb des laufenden Jahres', () {
      expect(
        formatGermanWeekdayDate(DateTime(2025, 12, 3), today: today),
        'Mi., 3. Dez. 2025',
      );
    });
  });

  group('Datum mit Uhrzeit', () {
    test('zeigt Wochentag, Datum und Uhrzeit', () {
      expect(
        formatGermanDateTime(DateTime(2026, 11, 22, 18), today: today),
        'So., 22. Nov., 18:00',
      );
    });

    test('nennt heute, gestern und morgen beim Namen', () {
      expect(
        formatGermanDateTime(DateTime(2026, 12, 1, 18), today: today),
        'Heute, 18:00',
      );
      expect(
        formatGermanDateTime(DateTime(2026, 11, 30, 18), today: today),
        'Gestern, 18:00',
      );
      expect(
        formatGermanDateTime(DateTime(2026, 12, 2, 7, 5), today: today),
        'Morgen, 07:05',
      );
    });

    test('bleibt im Satz absolut', () {
      expect(
        formatGermanDateTime(
          DateTime(2026, 12, 1, 18),
          today: today,
          relative: false,
        ),
        'Di., 1. Dez., 18:00',
      );
    });

    test('nennt das Jahr außerhalb des laufenden Jahres', () {
      expect(
        formatGermanDateTime(DateTime(2025, 11, 22, 18), today: today),
        'Sa., 22. Nov. 2025, 18:00',
      );
    });
  });

  test('Uhrzeit mit zwei Stellen ohne Sekunden', () {
    expect(formatGermanTime(DateTime(2026, 10, 6, 4, 3, 9, 123)), '04:03');
    expect(formatGermanTime(DateTime(2026, 10, 6, 18, 52)), '18:52');
  });

  group('Relatives Datum', () {
    test('nennt heute, gestern und morgen, sonst das Datum', () {
      expect(formatGermanRelativeDate(today, today: today), 'Heute');
      expect(
        formatGermanRelativeDate(DateTime(2026, 11, 30), today: today),
        'Gestern',
      );
      expect(
        formatGermanRelativeDate(DateTime(2026, 12, 2), today: today),
        'Morgen',
      );
      expect(
        formatGermanRelativeDate(DateTime(2026, 11, 28), today: today),
        '28. Nov.',
      );
    });

    test('zeigt in Listen den Wochentag zum Datum', () {
      expect(
        formatGermanRelativeDate(
          DateTime(2026, 12, 3),
          today: today,
          weekday: true,
        ),
        'Do., 3. Dez.',
      );
      expect(
        formatGermanRelativeDate(
          DateTime(2026, 12, 2),
          today: today,
          weekday: true,
        ),
        'Morgen',
      );
    });
  });

  group('Ausgeschriebenes Datum', () {
    test('für Überschriften und VoiceOver', () {
      expect(
        formatGermanLongDate(DateTime(2026, 12, 1), today: today),
        'Dienstag, 1. Dezember',
      );
      expect(
        formatGermanLongDate(DateTime(2025, 12, 1), today: today),
        'Montag, 1. Dezember 2025',
      );
    });

    test('Monat mit Jahr für Monatsüberschriften', () {
      expect(formatGermanMonthYear(DateTime(2026, 11, 29)), 'November 2026');
    });
  });

  group('Uhr-Dauer', () {
    test('m:ss ohne führende Null, ab einer Stunde h:mm:ss', () {
      expect(formatGermanClockDuration(Duration.zero), '0:00');
      expect(formatGermanClockDuration(const Duration(seconds: 45)), '0:45');
      expect(formatGermanClockDuration(const Duration(minutes: 3)), '3:00');
      expect(
        formatGermanClockDuration(const Duration(minutes: 52, seconds: 9)),
        '52:09',
      );
      expect(
        formatGermanClockDuration(
          const Duration(hours: 1, minutes: 2, seconds: 3),
        ),
        '1:02:03',
      );
      expect(formatGermanClockDuration(const Duration(seconds: -5)), '0:00');
    });

    test('stimmt mit der Uhr-Dauer von Pausen und Cardio überein', () {
      for (final seconds in [0, 9, 60, 615, 3599, 3600, 3723, 36000]) {
        final duration = Duration(seconds: seconds);
        expect(
          formatGermanClockDuration(duration),
          formatClockDuration(duration),
        );
      }
    });
  });

  test('Zeitspanne in Worten, auf die Minute gerundet', () {
    expect(
      formatGermanSpan(const Duration(hours: 7, minutes: 18)),
      '7 h 18 min',
    );
    expect(formatGermanSpan(const Duration(hours: 8)), '8 h');
    expect(formatGermanSpan(const Duration(minutes: 45)), '45 min');
    expect(formatGermanSpan(const Duration(minutes: 129)), '2 h 9 min');
    expect(formatGermanSpan(const Duration(seconds: 89)), '1 min');
    expect(formatGermanSpan(const Duration(seconds: 90)), '2 min');
    expect(formatGermanSpan(Duration.zero), '0 min');
    expect(formatGermanSpan(const Duration(minutes: -3)), '0 min');
  });
}
