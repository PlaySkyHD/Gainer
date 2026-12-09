/// Feste Sensor-ID der Apple Watch im Vertrag der Pulsquelle
/// (`HeartRatePlatform.connect`). Werte der Uhr laufen wie Gurtwerte durch die
/// native Überwachung, nur ohne RR-Intervalle.
const appleWatchSensorId = 'apple-watch';

/// Anzeigename der Uhr als Pulsquelle.
const appleWatchSensorName = 'Apple Watch';

/// Apple Watch für Gainer: gekoppelt, Watch-App installiert, erreichbar.
class WatchAvailability {
  const WatchAvailability({
    this.supported = false,
    this.paired = false,
    this.appInstalled = false,
    this.reachable = false,
  });

  static const none = WatchAvailability();

  final bool supported;
  final bool paired;
  final bool appInstalled;
  final bool reachable;

  /// Die Uhr kann Pulsquelle sein.
  bool get isReady => paired && appInstalled;
}

/// Art der Workout-Sitzung, mit der die Watch-App startet.
enum WatchWorkoutKind { cardio, strength, measurement }

/// Was die Uhr gerade spiegelt.
enum WatchSessionKind { idle, cardio, recovery, strength, measurement }

/// Pulszone 1–5 für die Anzeige auf der Uhr.
class WatchZone {
  const WatchZone({
    required this.number,
    required this.lowerBpm,
    required this.upperBpm,
  });

  final int number;
  final int lowerBpm;
  final int upperBpm;

  @override
  bool operator ==(Object other) =>
      other is WatchZone &&
      other.number == number &&
      other.lowerBpm == lowerBpm &&
      other.upperBpm == upperBpm;

  @override
  int get hashCode => Object.hash(number, lowerBpm, upperBpm);
}

/// Satz, den die Uhr im Krafttraining zeigt.
class WatchSetState {
  const WatchSetState({
    required this.exerciseName,
    required this.setLabel,
    required this.setId,
    required this.canComplete,
    this.targetText,
  });

  final String exerciseName;

  /// „Satz 2 von 4“.
  final String setLabel;
  final String setId;

  /// Vorwerte machen den Satz vollständig; nur dann bietet die Uhr
  /// „Satz erledigt“ an.
  final bool canComplete;

  /// „80 kg × 8“ aus den Vorwerten; null ohne Vorwert.
  final String? targetText;

  @override
  bool operator ==(Object other) =>
      other is WatchSetState &&
      other.exerciseName == exerciseName &&
      other.setLabel == setLabel &&
      other.setId == setId &&
      other.canComplete == canComplete &&
      other.targetText == targetText;

  @override
  int get hashCode =>
      Object.hash(exerciseName, setLabel, setId, canComplete, targetText);
}

/// Pausentimer, den die Uhr im Krafttraining zeigt.
class WatchRestState {
  const WatchRestState({this.endsAtUtc, this.pausedRemainingSeconds});

  final DateTime? endsAtUtc;
  final int? pausedRemainingSeconds;

  @override
  bool operator ==(Object other) =>
      other is WatchRestState &&
      other.endsAtUtc == endsAtUtc &&
      other.pausedRemainingSeconds == pausedRemainingSeconds;

  @override
  int get hashCode => Object.hash(endsAtUtc, pausedRemainingSeconds);
}

/// Zustand der laufenden iPhone-Einheit, den die Uhr spiegelt. Enthält keine
/// erfassten Werte außer dem Zielwert aus den Vorwerten.
class WatchState {
  const WatchState({
    required this.kind,
    this.sessionId,
    this.title,
    this.startedAtUtc,
    this.zones = const [],
    this.set,
    this.rest,
    this.pausedAtUtc,
    this.pausedSeconds = 0,
  });

  static const idle = WatchState(kind: WatchSessionKind.idle);

  final WatchSessionKind kind;
  final String? sessionId;
  final String? title;
  final DateTime? startedAtUtc;
  final List<WatchZone> zones;
  final WatchSetState? set;
  final WatchRestState? rest;

  /// Beginn der offenen Cardio-Pause; null, solange die Einheit läuft.
  final DateTime? pausedAtUtc;

  /// Summe der abgeschlossenen Cardio-Pausen in Sekunden. Die Uhr zeigt die
  /// aktive Dauer: laufend ab Start + [pausedSeconds], pausiert stehend.
  final int pausedSeconds;

  @override
  bool operator ==(Object other) =>
      other is WatchState &&
      other.kind == kind &&
      other.sessionId == sessionId &&
      other.title == title &&
      other.startedAtUtc == startedAtUtc &&
      _sameZones(other.zones, zones) &&
      other.set == set &&
      other.rest == rest &&
      other.pausedAtUtc == pausedAtUtc &&
      other.pausedSeconds == pausedSeconds;

  static bool _sameZones(List<WatchZone> a, List<WatchZone> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    kind,
    sessionId,
    title,
    startedAtUtc,
    Object.hashAll(zones),
    set,
    rest,
    pausedAtUtc,
    pausedSeconds,
  );
}

enum WatchCommandType { completeSet, end, pause, resume }

/// Befehl der Uhr. Gilt nur für die Einheit [sessionId]; die Prüfung macht
/// der Empfänger.
class WatchCommand {
  const WatchCommand({required this.type, required this.sessionId, this.setId});

  final WatchCommandType type;
  final String sessionId;
  final String? setId;
}

/// Jüngste HRV (SDNN) aus Apple Health, gemessen von der Apple Watch.
class HeartRateVariabilityReading {
  const HeartRateVariabilityReading({
    required this.sdnnMs,
    required this.endedAtUtc,
  });

  final double sdnnMs;
  final DateTime endedAtUtc;
}

/// Verbindung zur Gainer-Watch-App und HRV aus Apple Health.
abstract interface class WatchPlatform {
  Future<WatchAvailability> readAvailability();

  /// Startet die Watch-App mit einer Workout-Sitzung; false ohne bereite Uhr.
  Future<bool> startWorkout(WatchWorkoutKind kind, {String? activityType});

  /// Sendet den Zustand; [WatchState.idle] beendet die Sitzung der Uhr.
  Future<void> updateState(WatchState state);

  /// Liefert und leert die noch nicht verarbeiteten Befehle der Uhr.
  Future<List<WatchCommand>> takeCommands();

  /// Meldet, dass neue Befehle bereitliegen.
  Stream<void> get commandsAvailable;

  Future<void> requestHeartRateVariabilityAuthorization();

  /// Jüngster SDNN-Wert, der nach [since] endete; null ohne Wert.
  Future<HeartRateVariabilityReading?> readLatestHeartRateVariability({
    required DateTime since,
  });
}

/// Ruhemessung mit der Uhr: Watch-App für die Messung starten und beenden,
/// SDNN lesen. Der Watch-Coordinator des Kontos setzt das um.
abstract interface class WatchMeasurementLink {
  /// Fragt die Leseberechtigung für SDNN an und startet die Watch-App.
  Future<void> beginMeasurement(String sessionId);

  /// Beendet die Messung auf der Uhr.
  void endMeasurement(String sessionId);

  /// Jüngster SDNN-Wert der letzten 24 h in ms, gerundet und auf 1–300
  /// begrenzt; null ohne Wert.
  Future<int?> readRecentSdnnMs();
}
