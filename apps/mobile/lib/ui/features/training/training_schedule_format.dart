import '../../../domain/models/training/training_schedule.dart';
import '../../core/german_date_time.dart';

const _weekdayShort = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];
const _weekdayLong = [
  'Montag',
  'Dienstag',
  'Mittwoch',
  'Donnerstag',
  'Freitag',
  'Samstag',
  'Sonntag',
];

/// „Mo“ … „So“.
String scheduleWeekdayShort(LocalDay day) => _weekdayShort[day.weekday - 1];

/// „Montag“ … „Sonntag“ für Slot [index] der festen Tage (0 = Montag).
String scheduleWeekdayLong(int index) => _weekdayLong[index];

/// „Do., 22. Okt.“ nach der Datumsregel (Wochentag mit Datum), außerhalb
/// des Jahres von [today] mit Jahr.
String scheduleDateLabel(LocalDay day, {LocalDay? today}) =>
    formatGermanWeekdayDate(day.toDateTime(), today: today?.toDateTime());

/// Kurzer Tag für Hinweise und Aktionen mitten im Satz („am …“, „auf …“,
/// „von …“): innerhalb von sechs Tagen um [today] der Wochentag („Do“),
/// sonst „Do., 5. Nov.“. Nie „Heute“ oder „Morgen“, weil der Text danach als
/// Tageszeit („am Morgen“) gelesen würde.
String scheduleDayShort(LocalDay day, LocalDay today) =>
    today.daysUntil(day).abs() < 7
    ? scheduleWeekdayShort(day)
    : scheduleDateLabel(day, today: today);

/// Kurzer Statustext eines geplanten Trainings, z. B. „Verschoben auf Di“.
String scheduledStatusLabel(ScheduledTraining training, LocalDay today) =>
    switch (training.status) {
      ScheduledTrainingStatus.planned => 'Geplant',
      ScheduledTrainingStatus.done => 'Erledigt',
      ScheduledTrainingStatus.missed => 'Verpasst',
      ScheduledTrainingStatus.insteadOf =>
        'Stattdessen: ${training.instead.map((w) => w.title).join(', ')}',
      ScheduledTrainingStatus.moved =>
        'Verschoben auf ${scheduleDayShort(training.movedToDate!, today)}',
      ScheduledTrainingStatus.skipped => 'Übersprungen',
    };
