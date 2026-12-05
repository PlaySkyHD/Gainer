import '../../../domain/models/timer/training_rest_settings.dart';

/// Uhr-Dauer für Training und Cardio: „m:ss“ ohne führende Null („3:00“,
/// „0:45“), ab einer Stunde „h:mm:ss“ („1:02:03“). Negative Werte zeigen
/// „0:00“. Pausen, Trainingszeit, Shortcuts, Phasen und Cardio-Dauern nutzen
/// alle diese eine Regel; eine Einheit steht nur dort dahinter, wo die Zahl
/// sonst mehrdeutig wäre (Fließtext).
String formatClockDuration(Duration duration) {
  final total = duration.isNegative ? Duration.zero : duration;
  final hours = total.inHours;
  final seconds = (total.inSeconds % 60).toString().padLeft(2, '0');
  if (hours == 0) return '${total.inMinutes}:$seconds';
  final minutes = (total.inMinutes % 60).toString().padLeft(2, '0');
  return '$hours:$minutes:$seconds';
}

/// Countdown des Pausentimers nach [formatClockDuration], etwa „3:00“.
String formatRestTimerCountdown(int seconds) =>
    formatClockDuration(Duration(seconds: seconds));

/// Dauer für VoiceOver ausgeschrieben, etwa „2 Minuten“ oder „1 Minute
/// 30 Sekunden“.
String spokenRestDuration(int seconds) {
  final minutes = seconds ~/ 60;
  final rest = seconds % 60;
  return [
    if (minutes > 0) '$minutes ${minutes == 1 ? 'Minute' : 'Minuten'}',
    if (rest > 0 || minutes == 0) '$rest ${rest == 1 ? 'Sekunde' : 'Sekunden'}',
  ].join(' ');
}

/// Beschriftung einer Pausenart, etwa im Schnellstart „Aufwärmen · 2:00“.
String restKindLabel(RestKind kind) => switch (kind) {
  RestKind.warmup => 'Aufwärmen',
  RestKind.normal => 'Normal',
};

/// Name der Pause für VoiceOver, etwa „Aufwärmpause 2 Minuten starten“.
String restKindPauseName(RestKind kind) => switch (kind) {
  RestKind.warmup => 'Aufwärmpause',
  RestKind.normal => 'Normale Pause',
};
