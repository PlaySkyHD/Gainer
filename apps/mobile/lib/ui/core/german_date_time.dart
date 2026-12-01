/// Lokale Zeit als „26.10.2026, 14:03“ (deutsch, ohne Sekunden und Zeitzone).
String formatGermanDateTime(DateTime value) {
  final local = value.toLocal();
  String two(int number) => number.toString().padLeft(2, '0');
  return '${two(local.day)}.${two(local.month)}.${local.year}, '
      '${two(local.hour)}:${two(local.minute)}';
}

/// Lokales Datum als „26.10.2026“ (deutsch, ohne Uhrzeit).
String formatGermanDate(DateTime value) {
  final local = value.toLocal();
  String two(int number) => number.toString().padLeft(2, '0');
  return '${two(local.day)}.${two(local.month)}.${local.year}';
}

/// Die drei Datumsformate der Oberfläche. Andere Schreibweisen vermeiden.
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

/// Lang: „Dienstag, 1. Dezember“, mit Jahr außerhalb des laufenden Jahres.
String formatGermanLongDate(DateTime value, {DateTime? today}) {
  final local = value.toLocal();
  final year = local.year == (today ?? DateTime.now()).year
      ? ''
      : ' ${local.year}';
  return '${_weekdaysLong[local.weekday - 1]}, ${local.day}. '
      '${_monthsLong[local.month - 1]}$year';
}

/// Mittel: „1. Dez.“, mit Jahr außerhalb des laufenden Jahres
/// („1. Dez. 2025“).
String formatGermanMediumDate(DateTime value, {DateTime? today}) {
  final local = value.toLocal();
  final year = local.year == (today ?? DateTime.now()).year
      ? ''
      : ' ${local.year}';
  return '${local.day}. ${_monthsShort[local.month - 1]}$year';
}

/// Kurz: „Di., 1.12.“ für Listen und knappe Zeilen.
String formatGermanShortDate(DateTime value) {
  final local = value.toLocal();
  return '${_weekdaysShort[local.weekday - 1]} ${local.day}.${local.month}.';
}

/// Relativ, wo es hilft: „Heute“, „Gestern“, „Morgen“, sonst mittel.
String formatGermanRelativeDate(DateTime value, {DateTime? today}) {
  final now = (today ?? DateTime.now()).toLocal();
  final local = value.toLocal();
  final difference = DateTime(
    local.year,
    local.month,
    local.day,
  ).difference(DateTime(now.year, now.month, now.day)).inDays;
  return switch (difference) {
    0 => 'Heute',
    -1 => 'Gestern',
    1 => 'Morgen',
    _ => formatGermanMediumDate(local, today: now),
  };
}
