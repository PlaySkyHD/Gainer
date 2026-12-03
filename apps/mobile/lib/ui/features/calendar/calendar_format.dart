import '../../../domain/models/body/body_weight_format.dart';
import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/training/training_schedule.dart';
import '../../../domain/models/training/workout_input.dart';
import '../../core/components/gainer_calendar.dart' show gainerMonthNames;
import '../../core/german_date_time.dart';

/// „Oktober 2026“.
String calendarMonthTitle(LocalDay month) =>
    formatGermanMonthYear(month.toDateTime());

const _weekdaysShort = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];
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

/// Kennung über dem Titel der Übersicht (Spec 9.1): „Di · 1. Dezember“.
/// Außerhalb des Jahres von [today] mit Jahr und kurzem Monat („Mo · 30.
/// Sept. 2025“), damit die Kennung höchstens 20 Zeichen hat.
String calendarEyebrow(LocalDay day, LocalDay today) {
  final weekday = _weekdaysShort[day.weekday - 1];
  if (day.year == today.year) {
    return '$weekday · ${day.day}. ${gainerMonthNames[day.month - 1]}';
  }
  return '$weekday · ${day.day}. ${_monthsShort[day.month - 1]} ${day.year}';
}

/// Ausgeschrieben für VoiceOver: „Donnerstag, 22. Oktober“, außerhalb des
/// Jahres von [today] mit Jahr.
String calendarDayLabel(LocalDay day, {LocalDay? today}) =>
    formatGermanLongDate(day.toDateTime(), today: today?.toDateTime());

/// Gewicht in der Kontoeinheit mit höchstens einer Nachkommastelle:
/// „82,4 kg“, „82 kg“, „181,7 lbs“.
String calendarWeight(double kg, WeightUnit unit) => formatBodyWeight(kg, unit);

/// „2.350 von 2.600 kcal“ bzw. „2.350 kcal“ ohne Ziel.
String calendarKcal(double value, double? target) =>
    '${_withTarget(value, target, 0)} kcal';

/// „142 von 180 g“ bzw. „142 g“ ohne Ziel.
String calendarGrams(double value, double? target, {int decimals = 0}) =>
    '${_withTarget(value, target, decimals)} g';

/// Makro-Fortschritt kompakt: „120 / 332 g“, ohne Ziel „120 g“, ohne Wert
/// „– / 332 g“. Salz nutzt eine Nachkommastelle ([decimals]).
String calendarGramsOf(double? value, double? target, {int decimals = 0}) {
  String number(double v) => formatGermanNumber(v, maxDecimals: decimals);
  final actual = value == null ? '–' : number(value);
  return target == null ? '$actual g' : '$actual / ${number(target)} g';
}

/// Ganze Zahl, z. B. die Kalorien der Ernährungsübersicht: „1.200“.
String calendarWholeNumber(double value) =>
    formatGermanNumber(value, maxDecimals: 0);

String _withTarget(double value, double? target, int decimals) {
  String number(double v) => formatGermanNumber(v, maxDecimals: decimals);
  return target == null
      ? number(value)
      : '${number(value)} von ${number(target)}';
}
