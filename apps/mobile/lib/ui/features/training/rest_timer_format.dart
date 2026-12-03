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
