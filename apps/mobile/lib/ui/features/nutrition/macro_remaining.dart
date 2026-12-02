import '../../../domain/models/german_number_format.dart';

/// Rest eines Makros unter dem Balken: „noch 60 g“, „12 g über Ziel“ oder
/// „Ziel erreicht“. Gerechnet aus ganzen Gramm wie der Wert „105 / 165 g“,
/// damit die Zahlen zusammenpassen.
///
/// Null ohne Ziel, ohne erfassten Wert oder wenn ein Eintrag des Tages für
/// dieses Makro keinen Wert hat ([complete] false): Eine Teilsumme wäre
/// kein verlässlicher Rest.
String? macroRemainingCaption({
  required double? consumed,
  required double? target,
  required bool complete,
}) {
  if (!complete || consumed == null || target == null || target <= 0) {
    return null;
  }
  final left = target.round() - consumed.round();
  if (left == 0) return 'Ziel erreicht';
  final grams = formatGermanNumber(left.abs().toDouble(), maxDecimals: 0);
  return left > 0 ? 'noch $grams g' : '$grams g über Ziel';
}

/// Über dem Ziel in ganzen Gramm, passend zu [macroRemainingCaption].
bool macroOverTarget({required double? consumed, required double? target}) =>
    consumed != null &&
    target != null &&
    target > 0 &&
    consumed.round() > target.round();
