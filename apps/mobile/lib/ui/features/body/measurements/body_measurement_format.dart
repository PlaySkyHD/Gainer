import '../../../../domain/models/body/body_measurement.dart';
import '../../../../domain/models/german_number_format.dart';
import '../../../core/german_date_time.dart';

/// „82,5 cm“; Zahl und Einheit bleiben auf einer Zeile.
String formatCentimeters(double centimeters) =>
    '${formatGermanNumber(centimeters)}\u00a0cm';

/// „+0,5 cm“, „−1,5 cm“ oder „unverändert“, ohne Bewertung.
String formatMeasureChange(int tenths) {
  if (tenths == 0) return 'unverändert';
  return '${tenths > 0 ? '+' : ''}${formatCentimeters(tenths / 10)}';
}

/// „12. Dez.“; außerhalb des Jahres von [today] mit Jahr.
String formatMeasureDate(String localDate, DateTime today) =>
    formatGermanDate(DateTime.parse(localDate), today: today);

/// „12. Dezember“ für die Fragen beim Löschen; außerhalb des Jahres von [today]
/// mit Jahr.
String formatMeasureLongDate(String localDate, DateTime today) {
  final day = DateTime.parse(localDate);
  final year = day.year == today.year ? '' : ' ${day.year}';
  return '${day.day}. ${germanMonthName(day.month)}$year';
}

/// Zeile unter einem Maß: Veränderung zur vorherigen Messung oder, bei nur
/// einer, ihr Tag.
String formatSincePrevious(BodyMeasureSeries series, DateTime today) {
  final previous = series.previous;
  final change = series.tenthsSincePrevious;
  if (previous == null || change == null) {
    return 'gemessen am ${formatMeasureDate(series.latest.localDate, today)}';
  }
  return '${formatMeasureChange(change)} seit '
      '${formatMeasureDate(previous.localDate, today)}';
}

/// Alle Werte eines Tages: „Taille 82,5 · Hüfte 98 cm“.
String formatMeasuredDay(BodyMeasurementDay day) {
  final values = [
    for (final MapEntry(key: measure, :value) in day.values.entries)
      '${measure.label} ${formatGermanNumber(value)}',
  ];
  return '${values.join(' · ')}\u00a0cm';
}
