import '../../../domain/models/training/workout_input.dart';
import '../../../domain/models/training/workout_model.dart';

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
    required this.position,
    required this.count,
    required this.done,
    this.targetText,
    this.isWarmup = false,
    this.nextIsNewExercise = false,
    this.input,
  });

  final String exerciseName;

  /// „Satz 2 von 4“; für Uhren vor #821, die keine Satzpunkte kennen.
  final String setLabel;
  final String setId;

  /// Vorwerte machen den Satz vollständig; nur dann bietet die Uhr
  /// „Satz erledigt“ an.
  final bool canComplete;

  /// Position des Satzes unter allen Sätzen seiner Übung (1-basiert) und
  /// Zahl dieser Sätze.
  final int position;
  final int count;

  /// Ob jeder Satz der Übung als erfasst zählt, in Satzreihenfolge; daraus
  /// zeichnet die Uhr die Satzpunkte.
  final List<bool> done;

  /// „80 kg × 8“ aus den Vorwerten; null ohne Vorwert.
  final String? targetText;
  final bool isWarmup;

  /// Der Satz gehört zu einer anderen Übung als der zuletzt erledigte; die
  /// Pause zeigt dann „Nächste Übung“.
  final bool nextIsNewExercise;

  /// Werte-Eingabe mit der Krone (#832); null bei Übungen, die die Uhr nicht
  /// einstellen kann.
  final WatchSetInput? input;

  @override
  bool operator ==(Object other) =>
      other is WatchSetState &&
      other.exerciseName == exerciseName &&
      other.setLabel == setLabel &&
      other.setId == setId &&
      other.canComplete == canComplete &&
      other.position == position &&
      other.count == count &&
      _sameItems(other.done, done) &&
      other.targetText == targetText &&
      other.isWarmup == isWarmup &&
      other.nextIsNewExercise == nextIsNewExercise &&
      other.input == input;

  @override
  int get hashCode => Object.hash(
    exerciseName,
    setLabel,
    setId,
    canComplete,
    position,
    count,
    Object.hashAll(done),
    targetText,
    isWarmup,
    nextIsNewExercise,
    input,
  );
}

/// Startwerte der Kronen-Eingabe für den nächsten offenen Satz (#832). Das
/// Feld zeigt der Uhr, dass das iPhone Werte in „Satz erledigt“ übernimmt.
class WatchSetInput {
  const WatchSetInput({
    required this.exerciseKind,
    required this.weightUnit,
    this.weightKg,
    this.repetitions,
    this.measured = notMeasured,
    this.previousText,
    this.valuesChangedAtUtc,
  });

  final ExerciseKind exerciseKind;
  final WeightUnit weightUnit;

  /// Startwerte: Wert am iPhone, Vorwert derselben Position oder letzter
  /// erfasster Satz derselben Übung; null = „–“.
  final double? weightKg;
  final int? repetitions;

  /// Nur bei Übungen auf Zeit oder Strecke (#1189).
  final MeasuredValues measured;

  /// „80 × 8“ wie in der Satzzeile am iPhone; null ohne Vorwert.
  final String? previousText;

  /// Letzte Änderung von Gewicht, Wiederholungen, Dauer oder Strecke dieses
  /// Satzes am iPhone; null ohne.
  final DateTime? valuesChangedAtUtc;

  @override
  bool operator ==(Object other) =>
      other is WatchSetInput &&
      other.exerciseKind == exerciseKind &&
      other.weightUnit == weightUnit &&
      other.weightKg == weightKg &&
      other.repetitions == repetitions &&
      other.measured == measured &&
      other.previousText == previousText &&
      other.valuesChangedAtUtc == valuesChangedAtUtc;

  @override
  int get hashCode => Object.hash(
    exerciseKind,
    weightUnit,
    weightKg,
    repetitions,
    measured,
    previousText,
    valuesChangedAtUtc,
  );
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
    this.hasSets,
    this.allSetsDone = false,
    this.activeEnergyKcal,
    this.distanceMeters,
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

  /// Krafttraining: Das Training hat mindestens einen Satz. Null bei anderen
  /// Einheiten.
  final bool? hasSets;

  /// Krafttraining: Es gibt Sätze, aber keinen offenen mehr.
  final bool allSetsDone;

  /// Gezählte Energie der Uhr in ganzen kcal; null ohne Uhrenergie.
  final double? activeEnergyKcal;

  /// Gemessene Distanz der Cardio-Einheit in ganzen Metern; null ohne
  /// Messung.
  final double? distanceMeters;

  @override
  bool operator ==(Object other) =>
      other is WatchState &&
      other.kind == kind &&
      other.sessionId == sessionId &&
      other.title == title &&
      other.startedAtUtc == startedAtUtc &&
      _sameItems(other.zones, zones) &&
      other.set == set &&
      other.rest == rest &&
      other.pausedAtUtc == pausedAtUtc &&
      other.pausedSeconds == pausedSeconds &&
      other.hasSets == hasSets &&
      other.allSetsDone == allSetsDone &&
      other.activeEnergyKcal == activeEnergyKcal &&
      other.distanceMeters == distanceMeters;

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
    hasSets,
    allSetsDone,
    activeEnergyKcal,
    distanceMeters,
  );
}

bool _sameItems<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

enum WatchCommandType { completeSet, end, pause, resume, adjustRest, endRest }

/// Schritt, um den „−15 s“ und „+15 s“ der Uhr den Pausentimer verschieben.
/// Andere Verschiebungen verwirft das iPhone.
const watchRestStepSeconds = 15;

/// Befehl der Uhr. Gilt nur für die Einheit [sessionId]; die Prüfung macht
/// der Empfänger.
class WatchCommand {
  const WatchCommand({
    required this.type,
    required this.sessionId,
    this.setId,
    this.deltaSeconds,
    this.values,
  });

  final WatchCommandType type;
  final String sessionId;
  final String? setId;

  /// Verschiebung des Pausentimers für [WatchCommandType.adjustRest]:
  /// −[watchRestStepSeconds] oder +[watchRestStepSeconds].
  final int? deltaSeconds;

  /// Auf der Uhr gezeigte Werte für [WatchCommandType.completeSet] (#832);
  /// null bei einer Uhr ohne Krone. Prüfung und Übernahme macht der Empfänger.
  final WatchSetValues? values;
}

/// Werte von „Satz erledigt“ der Uhr (#832).
class WatchSetValues {
  const WatchSetValues({
    this.weightKg,
    this.repetitions,
    this.durationSeconds,
    this.distanceMeters,
    this.editedAtUtc,
  });

  final double? weightKg;
  final int? repetitions;
  final int? durationSeconds;
  final int? distanceMeters;

  /// Zeit der letzten Drehung; null ohne Drehung.
  final DateTime? editedAtUtc;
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
