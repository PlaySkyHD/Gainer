/// Zahl mit deutschem Komma, Tausenderpunkt und höchstens [maxDecimals]
/// Nachkommastellen ohne überflüssige Nullen, z. B. „82,5“, „82“,
/// „1.102,3“, „−0,4“. Negative Werte tragen das typografische Minus „−“;
/// was auf null rundet, steht ohne Vorzeichen.
///
/// Einziger Zahlenformatierer der App: Gewicht, Cardio, Kalender und
/// Übersicht nutzen ihn, damit Zahlen überall gleich aussehen.
String formatGermanNumber(num value, {int maxDecimals = 1}) {
  var text = value.abs().toStringAsFixed(maxDecimals);
  if (text.contains('.')) {
    text = text
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }
  final parts = text.split('.');
  final grouped = parts.first.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '.',
  );
  final result = parts.length > 1 ? '$grouped,${parts[1]}' : grouped;
  return value < 0 && double.parse(text) != 0 ? '−$result' : result;
}
