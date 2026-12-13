// Datums-, Uhrzeit- und Dauerformate der Oberfläche, an iOS angelehnt. Andere
// Schreibweisen vermeiden:
// - Datum ohne Wochentag: „1. Dez.“, Jahr nur außerhalb des laufenden Jahres
//   („1. Dez. 2025“) – [formatGermanDate].
// - Mit Wochentag (Listen, Planung, Tagesansicht): „Do., 3. Dez.“ –
//   [formatGermanWeekdayDate].
// - Mit Uhrzeit: „So., 22. Nov., 18:00“ bzw. „Heute, 18:00“ –
//   [formatGermanDateTime], Uhrzeit allein [formatGermanTime].
// - Relativ nur, wo es um „jetzt“ geht: „Heute“, „Gestern“, „Morgen“ –
//   [formatGermanRelativeDate]; nie „vor 3 Tagen“ neben einem Datum.
// - Ausgeschrieben nur in Überschriften und VoiceOver: „Dienstag, 1. Dezember“
//   – [formatGermanLongDate], Monatsüberschrift [formatGermanMonthYear].
// - Uhr-Dauer „m:ss“ ohne führende Null, ab einer Stunde „h:mm:ss“ –
//   [formatGermanClockDuration]; Zeitspanne in Worten „7 h 18 min“ –
//   [formatGermanSpan].
//
// Wer [today] weglässt, vergleicht mit `clock.now()`, also der Geräteuhr
// außerhalb von Tests. Tests geben [today] vor oder setzen die Uhr mit
// `withClock`, damit die Jahresregel nicht vom Testdatum abhängt.

import 'package:clock/clock.dart';

const _monthsLong = [
  'Januar',
  'Februar',
  'März',
  'April',
  'Mai',
  'Juni',
  'Juli',
  'August',
  'September',
  'Oktober',
  'November',
  'Dezember',
];
const _monthsShort = [
  'Jan.',
  'Feb.',
  'März',
  'Apr.',
  'Mai',
  'Juni',
  'Juli',
  'Aug.',
  'Sept.',
  'Okt.',
  'Nov.',
  'Dez.',
];
const _weekdaysLong = [
  'Montag',
  'Dienstag',
  'Mittwoch',
  'Donnerstag',
  'Freitag',
  'Samstag',
  'Sonntag',
];
const _weekdaysShort = ['Mo.', 'Di.', 'Mi.', 'Do.', 'Fr.', 'Sa.', 'So.'];

String _two(int number) => number.toString().padLeft(2, '0');

/// „ 2025“ außerhalb des Jahres von [today], sonst leer.
String _yearSuffix(DateTime local, DateTime? today) =>
    local.year == (today ?? clock.now()).toLocal().year ? '' : ' ${local.year}';

/// Abstand in Kalendertagen von [today] zu [local]: 0 heute, −1 gestern.
int _dayOffset(DateTime local, DateTime? today) {
  final now = (today ?? clock.now()).toLocal();
  return DateTime.utc(
    local.year,
    local.month,
    local.day,
  ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
}

String? _relativeDay(DateTime local, DateTime? today) =>
    switch (_dayOffset(local, today)) {
      0 => 'Heute',
      -1 => 'Gestern',
      1 => 'Morgen',
      _ => null,
    };

/// Datum ohne Wochentag: „1. Dez.“, außerhalb des laufenden Jahres
/// „1. Dez. 2025“.
String formatGermanDate(DateTime value, {DateTime? today}) {
  final local = value.toLocal();
  return '${local.day}. ${_monthsShort[local.month - 1]}'
      '${_yearSuffix(local, today)}';
}

/// Datum mit Wochentag für Listen, Planung und Tagesansichten:
/// „Do., 3. Dez.“, außerhalb des laufenden Jahres „Mi., 3. Dez. 2025“.
String formatGermanWeekdayDate(DateTime value, {DateTime? today}) {
  final local = value.toLocal();
  return '${_weekdaysShort[local.weekday - 1]}, '
      '${formatGermanDate(local, today: today)}';
}

/// Uhrzeit „18:00“, „04:03“ (24 Stunden, ohne Sekunden).
String formatGermanTime(DateTime value) {
  final local = value.toLocal();
  return '${_two(local.hour)}:${_two(local.minute)}';
}

/// Datum mit Uhrzeit: „So., 22. Nov., 18:00“; heute, gestern und morgen
/// „Heute, 18:00“. Im Satz („gültig bis …“) [relative] auf `false` setzen,
/// dann steht immer das Datum da.
String formatGermanDateTime(
  DateTime value, {
  DateTime? today,
  bool relative = true,
}) {
  final local = value.toLocal();
  final day =
      (relative ? _relativeDay(local, today) : null) ??
      formatGermanWeekdayDate(local, today: today);
  return '$day, ${formatGermanTime(local)}';
}

/// „Heute“, „Gestern“, „Morgen“, sonst das Datum nach [formatGermanDate] bzw.
/// mit [weekday] nach [formatGermanWeekdayDate]. Nur für eigenständige Werte
/// (Zeilenwert, Listenbeschriftung), nicht mitten im Satz.
String formatGermanRelativeDate(
  DateTime value, {
  DateTime? today,
  bool weekday = false,
}) {
  final local = value.toLocal();
  return _relativeDay(local, today) ??
      (weekday
          ? formatGermanWeekdayDate(local, today: today)
          : formatGermanDate(local, today: today));
}

/// Ausgeschrieben für Überschriften und VoiceOver: „Dienstag, 1. Dezember“,
/// außerhalb des laufenden Jahres mit Jahr.
String formatGermanLongDate(DateTime value, {DateTime? today}) {
  final local = value.toLocal();
  return '${_weekdaysLong[local.weekday - 1]}, ${local.day}. '
      '${_monthsLong[local.month - 1]}${_yearSuffix(local, today)}';
}

/// Monatsüberschrift: „November 2026“.
String formatGermanMonthYear(DateTime value) {
  final local = value.toLocal();
  return '${_monthsLong[local.month - 1]} ${local.year}';
}

/// Ausgeschriebener Monat: 10 → „Oktober“.
String germanMonthName(int month) => _monthsLong[month - 1];

/// Ausgeschriebener Wochentag: 1 (Montag) → „Montag“.
String germanWeekdayName(int weekday) => _weekdaysLong[weekday - 1];

/// Abgekürzter Monat wie im Datum: 10 → „Okt.“, 3 → „März“.
String germanMonthShort(int month) => _monthsShort[month - 1];

/// Uhr-Dauer „m:ss“ ohne führende Null („3:00“, „0:45“), ab einer Stunde
/// „h:mm:ss“ („1:02:03“). Negative Werte zeigen „0:00“.
String formatGermanClockDuration(Duration duration) {
  final total = duration.isNegative ? Duration.zero : duration;
  final hours = total.inHours;
  final seconds = _two(total.inSeconds % 60);
  if (hours == 0) return '${total.inMinutes}:$seconds';
  return '$hours:${_two(total.inMinutes % 60)}:$seconds';
}

/// Zeitspanne in Worten, auf die Minute gerundet: „7 h 18 min“, „8 h“,
/// „45 min“. Negative Werte zeigen „0 min“.
String formatGermanSpan(Duration duration) {
  final minutes = duration.isNegative ? 0 : (duration.inSeconds + 30) ~/ 60;
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  if (hours == 0) return '$rest min';
  return rest == 0 ? '$hours h' : '$hours h $rest min';
}
