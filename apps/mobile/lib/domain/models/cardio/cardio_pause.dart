/// Abgeschlossene Pause einer Cardio-Einheit in ganzen Sekunden ab Start,
/// halboffen `[startOffsetSeconds, endOffsetSeconds)`.
class CardioPause {
  const CardioPause({
    required this.startOffsetSeconds,
    required this.endOffsetSeconds,
  });

  /// Höchstzahl laut Server.
  static const maxPauses = 200;

  factory CardioPause.fromJson(Map<String, dynamic> json) => CardioPause(
    startOffsetSeconds: (json['startOffsetSeconds'] as num).toInt(),
    endOffsetSeconds: (json['endOffsetSeconds'] as num).toInt(),
  );

  final int startOffsetSeconds;
  final int endOffsetSeconds;

  int get durationSeconds => endOffsetSeconds - startOffsetSeconds;

  bool coversSecond(int seconds) =>
      seconds >= startOffsetSeconds && seconds < endOffsetSeconds;

  Map<String, Object?> toJson() => {
    'startOffsetSeconds': startOffsetSeconds,
    'endOffsetSeconds': endOffsetSeconds,
  };

  @override
  bool operator ==(Object other) =>
      other is CardioPause &&
      other.startOffsetSeconds == startOffsetSeconds &&
      other.endOffsetSeconds == endOffsetSeconds;

  @override
  int get hashCode => Object.hash(startOffsetSeconds, endOffsetSeconds);

  @override
  String toString() => 'CardioPause($startOffsetSeconds–$endOffsetSeconds)';

  /// Summe aller Pausen in Sekunden.
  static int totalSeconds(List<CardioPause> pauses) =>
      pauses.fold(0, (sum, pause) => sum + pause.durationSeconds);

  /// Liegt die Sekunde [seconds] seit Start in einer Pause?
  static bool isPaused(List<CardioPause> pauses, int seconds) =>
      pauses.any((pause) => pause.coversSecond(seconds));

  /// Aktive Sekunde zur Uhrzeit-Sekunde [seconds]: abzüglich aller vorher
  /// beendeten Pausen.
  static int activeSecond(List<CardioPause> pauses, int seconds) {
    var active = seconds;
    for (final pause in pauses) {
      if (pause.endOffsetSeconds <= seconds) active -= pause.durationSeconds;
    }
    return active;
  }

  /// Uhrzeit-Sekunde zur aktiven Sekunde [activeSeconds] (Umkehrung von
  /// [activeSecond]): Pausen, die bis dahin beginnen, verschieben sie nach
  /// hinten. Mit [inclusive] verschiebt auch eine Pause, die genau dort
  /// beginnt (Beginn einer Phase nach der Pause); sonst nicht (Ende).
  static int wallSecond(
    List<CardioPause> pauses,
    int activeSeconds, {
    bool inclusive = true,
  }) {
    var wall = activeSeconds;
    for (final pause in pauses) {
      final starts = inclusive
          ? pause.startOffsetSeconds <= wall
          : pause.startOffsetSeconds < wall;
      if (starts) wall += pause.durationSeconds;
    }
    return wall;
  }

  /// Vom Server akzeptierte Pausen bei [wallSeconds] Uhrzeit-Dauer: höchstens
  /// 200, aufsteigend ohne Überlappung, `0 < Beginn < Ende <= wallSeconds`
  /// und eine aktive Zeit > 0.
  static bool isValidList(List<CardioPause> pauses, int wallSeconds) {
    if (pauses.length > maxPauses) return false;
    var cursor = 0;
    for (final pause in pauses) {
      if (pause.startOffsetSeconds <= 0 ||
          pause.startOffsetSeconds < cursor ||
          pause.endOffsetSeconds <= pause.startOffsetSeconds ||
          pause.endOffsetSeconds > wallSeconds) {
        return false;
      }
      cursor = pause.endOffsetSeconds;
    }
    return wallSeconds - totalSeconds(pauses) > 0;
  }
}
