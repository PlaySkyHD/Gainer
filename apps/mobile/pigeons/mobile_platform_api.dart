import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/data/services/platform/generated/mobile_platform_api.dart',
    swiftOut: 'ios/Runner/MobilePlatformApi.g.swift',
    dartPackageName: 'gainer_mobile',
  ),
)
class PlatformHealthCheck {
  const PlatformHealthCheck({required this.available});

  final bool available;
}

/// Reports that an authorization request finished, not that access was granted.
enum PlatformAuthorizationRequestResult { requestCompleted }

/// Ergebnis eines Schreibversuchs nach Apple Health.
enum PlatformHealthWriteStatus { saved, alreadyPresent, notAuthorized }

/// Schreibrecht für Workouts in Apple Health, ohne nachzufragen gelesen.
enum PlatformWorkoutWriteAccess { notDetermined, denied, authorized }

/// Erscheinungsbild der nativen Oberflächen: `unspecified` folgt iOS, `light`
/// und `dark` erzwingen den Modus (Mehr › Darstellung).
enum PlatformInterfaceStyle { unspecified, light, dark }

/// Erlaubnis für Mitteilungen, ohne nachzufragen gelesen.
enum PlatformNotificationPermission { notDetermined, denied, authorized }

/// Eine Erinnerung zur Ortszeit, ohne Zeitzone. [id] ist stabil je Art und
/// Tag (`training.2026-10-24`), [destination] ein Ziel wie in `GainerRoute`.
class PlatformReminder {
  const PlatformReminder({
    required this.id,
    required this.destination,
    required this.title,
    required this.body,
    required this.year,
    required this.month,
    required this.day,
    required this.hour,
    required this.minute,
  });

  final String id;
  final String destination;
  final String title;
  final String body;
  final int year;
  final int month;
  final int day;
  final int hour;
  final int minute;
}

class PlatformCapturedImage {
  const PlatformCapturedImage({required this.bytes, required this.mimeType});

  final Uint8List bytes;
  final String mimeType;
}

/// Auswahl mehrerer Bilder in der gewählten Reihenfolge.
class PlatformPickedImages {
  const PlatformPickedImages({
    required this.images,
    required this.unreadableCount,
  });

  final List<PlatformCapturedImage> images;

  /// Gewählte Bilder, die iOS nicht laden oder lesen konnte.
  final int unreadableCount;
}

class PlatformBodyMassSample {
  const PlatformBodyMassSample({
    required this.uuid,
    required this.measuredAtUtcEpochMilliseconds,
    required this.weightKilograms,
    required this.sourceName,
    this.syncIdentifier,
  });

  final String uuid;
  final int measuredAtUtcEpochMilliseconds;
  final double weightKilograms;
  final String sourceName;

  /// `HKMetadataKeySyncIdentifier` der Probe; null bei fremden Quellen.
  final String? syncIdentifier;
}

/// Körperfett (Prozent) oder fettfreie Masse (kg) aus Apple Health.
class PlatformBodyCompositionSample {
  const PlatformBodyCompositionSample({
    required this.measuredAtUtcEpochMilliseconds,
    required this.value,
    required this.sourceName,
    this.syncIdentifier,
  });

  final int measuredAtUtcEpochMilliseconds;
  final double value;
  final String sourceName;

  /// `HKMetadataKeySyncIdentifier` der Probe; null bei fremden Quellen.
  final String? syncIdentifier;
}

/// Taillenumfang in cm aus Apple Health.
class PlatformWaistSample {
  const PlatformWaistSample({
    required this.uuid,
    required this.measuredAtUtcEpochMilliseconds,
    required this.centimeters,
    required this.sourceName,
    this.syncIdentifier,
  });

  final String uuid;
  final int measuredAtUtcEpochMilliseconds;
  final double centimeters;
  final String sourceName;

  /// `HKMetadataKeySyncIdentifier` der Probe; null bei fremden Quellen.
  final String? syncIdentifier;
}

/// Schlafanalyse einer Nacht: früheste Einschlafzeit bis späteste Aufwachzeit.
class PlatformSleepWindow {
  const PlatformSleepWindow({
    required this.bedtimeUtcEpochMilliseconds,
    required this.wakeUtcEpochMilliseconds,
    required this.asleepMinutes,
    required this.sourceName,
    required this.fromGainer,
  });

  final int bedtimeUtcEpochMilliseconds;
  final int wakeUtcEpochMilliseconds;
  final int asleepMinutes;
  final String sourceName;

  /// Wahr, wenn nur Gainer-eigene Proben vorliegen.
  final bool fromGainer;
}

class PlatformWorkoutExportResult {
  const PlatformWorkoutExportResult({
    required this.status,
    required this.syncIdentifier,
    required this.syncVersion,
    this.routeSaved,
  });

  final String status;
  final String syncIdentifier;
  final int syncVersion;

  /// Nur bei einem Export mit Strecke: true, wenn Apple Health die Route
  /// gespeichert hat; false ohne Route-Freigabe (Workout ohne Route). Null
  /// ohne Strecke.
  final bool? routeSaved;
}

class PlatformLiveActivityDetail {
  const PlatformLiveActivityDetail({
    required this.title,
    required this.exerciseName,
    required this.setIndex,
    required this.setCount,
    this.exerciseIndex,
    this.exerciseCount,
    this.targetText,
    this.setId,
    this.setInput,
    required this.allSetsDone,
  });

  final String title;
  final String exerciseName;
  final int setIndex;
  final int setCount;

  /// 1-basierte Position der Übung im Training.
  final int? exerciseIndex;
  final int? exerciseCount;

  /// Zielwert des nächsten Satzes aus dem Vorwert, z. B. „Ziel 60 kg × 10“.
  final String? targetText;

  /// Nächster offener Satz mit Startwerten für die Bedienzeile (#1188); beide
  /// fehlen, wenn kein Satz offen ist.
  final String? setId;
  final PlatformWatchSetInput? setInput;

  /// Es gibt Sätze, aber keinen offenen mehr.
  final bool allSetsDone;
}

/// „Satz erledigt“ der Live-Aktivität mit den gezeigten Werten (#1188).
class PlatformLiveSetCommand {
  const PlatformLiveSetCommand({
    required this.id,
    required this.sessionId,
    required this.setId,
    this.weightKg,
    this.repetitions,
    this.durationSeconds,
    this.distanceMeters,
    this.editedAtUtcEpochMilliseconds,
    required this.expiresAtUtcEpochMilliseconds,
  });

  final String id;
  final String sessionId;
  final String setId;
  final double? weightKg;
  final int? repetitions;
  final int? durationSeconds;
  final int? distanceMeters;

  /// Letzte Anpassung auf der Karte; fehlt ohne Anpassung.
  final int? editedAtUtcEpochMilliseconds;

  /// Danach gilt der Befehl als nicht bestätigt und darf nichts mehr ändern.
  final int expiresAtUtcEpochMilliseconds;
}

/// Ein Tag des Widgets „Heute“ mit lokalem Datum (`JJJJ-MM-TT`).
class PlatformTodayDay {
  const PlatformTodayDay({required this.localDate, required this.planText});

  final String localDate;
  final String planText;
}

/// Stand des Widgets „Heute“; die Zahlen gelten für den ersten Tag. Ohne
/// [valuesVisible] sind [days] leer und alle Zahlen null.
class PlatformTodaySnapshot {
  const PlatformTodaySnapshot({
    required this.schemaVersion,
    required this.generation,
    required this.updatedAtUtcEpochMilliseconds,
    required this.valuesVisible,
    required this.days,
    this.weekDone,
    this.weekGoal,
    this.energyTargetKcal,
    this.energyEatenKcal,
    this.proteinTargetGrams,
    this.proteinEatenGrams,
    this.proteinComplete,
  });

  final int schemaVersion;
  final int generation;
  final int updatedAtUtcEpochMilliseconds;
  final bool valuesVisible;
  final List<PlatformTodayDay> days;
  final int? weekDone;
  final int? weekGoal;
  final int? energyTargetKcal;
  final int? energyEatenKcal;
  final int? proteinTargetGrams;
  final int? proteinEatenGrams;
  final bool? proteinComplete;
}

/// Neutraler Zustand der Trainings-Live-Activity. Restzeiten werden aus dem
/// Zielzeitpunkt berechnet, nicht hochgezählt.
class PlatformLiveActivityState {
  const PlatformLiveActivityState({
    required this.sessionId,
    required this.timerPhase,
    required this.startedAtUtcEpochMilliseconds,
    required this.expired,
    required this.staleAtUtcEpochMilliseconds,
    this.timerTargetAtUtcEpochMilliseconds,
    this.pausedRemainingSeconds,
    this.restDurationSeconds,
    this.detail,
  });

  final String sessionId;

  /// One of `ready`, `running`, `paused`, `expired`.
  final String timerPhase;
  final int startedAtUtcEpochMilliseconds;
  final bool expired;
  final int staleAtUtcEpochMilliseconds;
  final int? timerTargetAtUtcEpochMilliseconds;
  final int? pausedRemainingSeconds;

  /// Dauer der aktuellen Pause in Sekunden; fehlt ohne Pause.
  final int? restDurationSeconds;
  final PlatformLiveActivityDetail? detail;
}

class PlatformRoute {
  const PlatformRoute({
    required this.destination,
    required this.source,
    required this.createdAtUtcEpochMilliseconds,
  });

  final String destination;
  final String source;
  final int createdAtUtcEpochMilliseconds;
}

/// Gefundener Pulsgurt mit Heart Rate Service (0x180D).
class PlatformHeartRateSensor {
  const PlatformHeartRateSensor({
    required this.id,
    required this.name,
    required this.isConnected,
    this.signalStrength,
  });

  /// `CBPeripheral.identifier` als UUID-String.
  final String id;
  final String name;
  final bool isConnected;

  /// RSSI in dBm; fehlt bei schon verbundenen Gurten.
  final int? signalStrength;
}

/// Ein Messwert des Gurts mit fortlaufender Sequenz je Überwachung.
class PlatformHeartRateSample {
  const PlatformHeartRateSample({
    required this.sequence,
    required this.atUtcEpochMilliseconds,
    required this.bpm,
    required this.rrIntervalsMs,
  });

  final int sequence;
  final int atUtcEpochMilliseconds;
  final int bpm;

  /// RR-Intervalle dieses Messwerts in ms, umgerechnet aus 1/1024 s.
  final List<int> rrIntervalsMs;
}

/// Phase einer Intervall-Vorlage mit eigenem Zielbereich.
class PlatformCardioPhase {
  const PlatformCardioPhase({
    required this.startOffsetSeconds,
    required this.durationSeconds,
    required this.name,
    this.zoneLowBpm,
    this.zoneHighBpm,
  });

  /// Sekunden ab Start der Einheit.
  final int startOffsetSeconds;
  final int durationSeconds;
  final String name;
  final int? zoneLowBpm;
  final int? zoneHighBpm;
}

/// Konfiguration der nativen Cardio-Überwachung (Puffer, Zonenalarm, Live Activity).
class PlatformCardioMonitoringConfig {
  const PlatformCardioMonitoringConfig({
    required this.sessionId,
    required this.title,
    required this.startedAtUtcEpochMilliseconds,
    required this.graceSeconds,
    required this.repeatSeconds,
    required this.warmupSeconds,
    required this.soundId,
    required this.alertsEnabled,
    required this.liveActivityEnabled,
    this.zoneLowBpm,
    this.zoneHighBpm,
    this.phases,
    this.voiceEnabled,
    this.voiceIntervalMinutes,
    this.pausedSeconds,
    this.pausedAtUtcEpochMilliseconds,
    this.targetDurationSeconds,
  });

  final String sessionId;

  /// Anzeigename der Sportart, z. B. „Rad-Ergometer“.
  final String title;
  final int startedAtUtcEpochMilliseconds;
  final int graceSeconds;
  final int repeatSeconds;
  final int warmupSeconds;

  /// Timerton für Alarme, siehe `playTimerSound`.
  final String soundId;
  final bool alertsEnabled;
  final bool liveActivityEnabled;

  /// Zielbereich ohne Phasen bzw. nach der letzten Phase.
  final int? zoneLowBpm;
  final int? zoneHighBpm;

  /// Phasen einer Vorlage, aufsteigend und ohne Überlappung; null oder leer
  /// heißt freie Einheit mit [zoneLowBpm]/[zoneHighBpm].
  final List<PlatformCardioPhase>? phases;

  /// Sprachansagen für Alarme und Phasenwechsel; null = aus.
  final bool? voiceEnabled;

  /// Regelmäßige Ansage von Dauer und Puls in Minuten; null oder 0 = aus.
  final int? voiceIntervalMinutes;

  /// Summe der abgeschlossenen Pausen in Sekunden; null = 0. Aktive Zeit =
  /// (jetzt bzw. [pausedAtUtcEpochMilliseconds]) − Start − Pausensumme.
  final int? pausedSeconds;

  /// Beginn der offenen Pause; null, solange die Einheit läuft. In der Pause
  /// schweigen Alarm und Ansagen, Aufwärmen und Phasen stehen still.
  final int? pausedAtUtcEpochMilliseconds;

  /// Zieldauer in aktiven Sekunden: Ist sie erreicht, kommt einmal „Zieldauer
  /// erreicht“, auch wenn die App ruht. Null ohne Zieldauer.
  final int? targetDurationSeconds;
}

/// Zustand von Bluetooth, Gurt und Überwachung samt neuen Messwerten.
class PlatformHeartRateStatus {
  const PlatformHeartRateStatus({
    required this.bluetoothState,
    required this.connectionState,
    required this.lastSequence,
    required this.samples,
    this.sensorId,
    this.sensorName,
    this.batteryPercent,
    this.latestBpm,
    this.latestAtUtcEpochMilliseconds,
    this.monitoringSessionId,
    this.zoneState,
    this.liveActivityState,
    this.watchActiveEnergyKcal,
    this.watchDistanceMeters,
    this.watchMetricsSessionId,
    this.watchMetricsAtUtcEpochMilliseconds,
  });

  /// One of `unknown`, `poweredOn`, `poweredOff`, `unauthorized`, `unsupported`, `resetting`.
  final String bluetoothState;

  /// One of `idle`, `connecting`, `connected`, `reconnecting`.
  final String connectionState;

  /// Höchste vergebene Sequenz der laufenden Überwachung, 0 ohne Werte.
  final int lastSequence;

  /// Messwerte mit Sequenz größer als die angefragte, aufsteigend.
  final List<PlatformHeartRateSample> samples;
  final String? sensorId;
  final String? sensorName;
  final int? batteryPercent;
  final int? latestBpm;
  final int? latestAtUtcEpochMilliseconds;

  /// Session der laufenden Überwachung; null, wenn keine läuft.
  final String? monitoringSessionId;

  /// One of `none`, `inZone`, `above`, `below`, `noSignal`; null ohne Überwachung.
  final String? zoneState;

  /// One of `running`, `disabled` (in den iOS-Einstellungen aus), `missing`
  /// (erlaubt, aber keine Activity), `dismissed` (lief und wurde entfernt,
  /// nicht erneut starten); null ohne Überwachung mit Live Activity.
  final String? liveActivityState;

  /// Aktive Energie der Uhr in kcal seit Beginn der Einheit
  /// [watchMetricsSessionId], kumulativ; null, wenn die Uhr keine liefert.
  final double? watchActiveEnergyKcal;

  /// Distanz der Uhr in Metern seit Beginn der Einheit, kumulativ; null, wenn
  /// die Uhr keine liefert.
  final double? watchDistanceMeters;

  /// Einheit (Cardio oder Training), zu der der Stand der Uhr gehört.
  final String? watchMetricsSessionId;

  /// Zeitpunkt des Stands der Uhr.
  final int? watchMetricsAtUtcEpochMilliseconds;
}

/// Beendete Cardio-Einheit für den Export nach Apple Health.
class PlatformCardioExport {
  const PlatformCardioExport({
    required this.accountId,
    required this.sessionId,
    required this.syncVersion,
    required this.activityType,
    required this.startedAtUtcEpochMilliseconds,
    required this.endedAtUtcEpochMilliseconds,
    required this.sampleIntervalSeconds,
    required this.heartRateBpm,
    this.distanceKm,
    this.energyKcal,
    this.energyMethod,
    this.pauses,
    this.trackOffsetsMs,
    this.trackLatitudesE6,
    this.trackLongitudesE6,
    this.trackAltitudesDm,
  });

  final String accountId;
  final String sessionId;
  final int syncVersion;

  /// Wire-Name der Sportart, z. B. `IndoorCycling` oder `Running`.
  final String activityType;
  final int startedAtUtcEpochMilliseconds;
  final int endedAtUtcEpochMilliseconds;
  final int sampleIntervalSeconds;

  /// Ein Wert je Intervall ab Start, 0 = kein Signal.
  final List<int> heartRateBpm;
  final double? distanceKm;
  final double? energyKcal;

  /// Herkunft der Energie (#820), z. B. `watch` oder `heartRate`. Bei `watch`
  /// schreibt der Export keine eigene Energie- oder Distanzprobe.
  final String? energyMethod;

  /// Pausen als flache Liste `[Beginn, Ende, Beginn, Ende, …]` in Sekunden ab
  /// Start; null oder leer ohne Pause. Der Export schreibt je Pause ein Pause-
  /// und ein Fortsetzen-Ereignis.
  final List<int>? pauses;

  /// Strecke (#823): Millisekunden ab Start, je Punkt; null ohne Strecke. Mit
  /// Strecke exportiert Swift ein Outdoor-Workout und hängt die Route über
  /// `HKWorkoutRouteBuilder` an.
  final List<int>? trackOffsetsMs;

  /// Breite und Länge in Grad · 10⁶, gleich lang wie [trackOffsetsMs].
  final List<int>? trackLatitudesE6;
  final List<int>? trackLongitudesE6;

  /// Höhe in Dezimetern je Punkt, null für fehlende Höhe; null ohne jede Höhe.
  final List<int?>? trackAltitudesDm;
}

/// Stand der GPS-Aufzeichnung einer Outdoor-Einheit (#823) samt neuen Punkten.
class PlatformGpsTrackStatus {
  const PlatformGpsTrackStatus({
    this.sessionId,
    required this.authorization,
    required this.preciseLocation,
    required this.paused,
    this.horizontalAccuracyMeters,
    this.speedMetersPerSecond,
    this.latestAtUtcEpochMilliseconds,
    required this.pointCount,
    required this.fromIndex,
    required this.offsetsMs,
    required this.latitudesE6,
    required this.longitudesE6,
    required this.altitudesDm,
  });

  /// Einheit, die gerade aufzeichnet; null ohne Aufzeichnung.
  final String? sessionId;

  /// One of `notDetermined`, `denied`, `restricted`, `whenInUse`, `always`.
  final String authorization;

  /// „Genauer Standort“ ist an (`accuracyAuthorization == .fullAccuracy`).
  final bool preciseLocation;

  /// In der Pause speichert der Recorder keine Punkte.
  final bool paused;

  /// Genauigkeit des letzten Orts (auch eines verworfenen); null ohne Ort.
  final double? horizontalAccuracyMeters;

  /// Geschwindigkeit des letzten Orts in m/s; null, wenn iOS keine gültige
  /// liefert.
  final double? speedMetersPerSecond;

  /// Zeit des letzten Orts.
  final int? latestAtUtcEpochMilliseconds;

  /// Gespeicherte Punkte insgesamt.
  final int pointCount;

  /// Index des ersten gelieferten Punkts (die Anfrage ab `fromIndex`).
  final int fromIndex;

  /// Millisekunden ab Start der Einheit (Wanduhr), streng steigend.
  final List<int> offsetsMs;

  /// Grad · 10⁶, gerundet.
  final List<int> latitudesE6;
  final List<int> longitudesE6;

  /// Meter · 10, gerundet; null bei Höhe ohne ausreichende Genauigkeit.
  final List<int?> altitudesDm;
}

/// Beendetes Krafttraining für den Export nach Apple Health (#804).
class PlatformCompletedWorkoutExport {
  const PlatformCompletedWorkoutExport({
    required this.accountId,
    required this.workoutId,
    required this.syncVersion,
    required this.startedAtUtcEpochMilliseconds,
    required this.completedAtUtcEpochMilliseconds,
    this.sampleIntervalSeconds,
    this.heartRateBpm,
    this.energyKcal,
    this.energyMethod,
  });

  final String accountId;
  final String workoutId;
  final int syncVersion;
  final int startedAtUtcEpochMilliseconds;
  final int completedAtUtcEpochMilliseconds;

  /// Intervall der Pulsreihe in Sekunden; null ohne Reihe.
  final int? sampleIntervalSeconds;

  /// Ein Wert je Intervall ab Start, 0 = kein Signal; null ohne Reihe. Der
  /// Export schreibt daraus Pulsproben, außer die Gainer-Watch-App hat im
  /// Zeitraum schon welche geschrieben.
  final List<int>? heartRateBpm;

  /// Aktive Energie des Trainings (#820); null ohne Energie.
  final double? energyKcal;

  /// Herkunft der Energie, z. B. `met` oder `watch`. Eine eigene Energieprobe
  /// schreibt der Export nur ohne `watch` und ohne Proben einer Apple Watch.
  final String? energyMethod;
}

/// Rohdaten eines neu erstellten Passkeys; Dart setzt daraus die WebAuthn-Antwort zusammen.
class PlatformPasskeyRegistration {
  const PlatformPasskeyRegistration({
    required this.credentialId,
    required this.clientDataJson,
    required this.attestationObject,
  });

  final Uint8List credentialId;
  final Uint8List clientDataJson;
  final Uint8List attestationObject;
}

/// Rohdaten einer Passkey-Anmeldung.
class PlatformPasskeyAssertion {
  const PlatformPasskeyAssertion({
    required this.credentialId,
    required this.clientDataJson,
    required this.authenticatorData,
    required this.signature,
    required this.userHandle,
  });

  final Uint8List credentialId;
  final Uint8List clientDataJson;
  final Uint8List authenticatorData;
  final Uint8List signature;
  final Uint8List userHandle;
}

/// Stand des Diktats. [status] ist `idle`, `listening`, `finished`,
/// `denied`, `unavailable` oder `failed`.
class PlatformDictationState {
  PlatformDictationState({required this.status, required this.transcript});

  String status;
  String transcript;
}

@HostApi()
abstract class MobilePlatformApi {
  @async
  PlatformHealthCheck getPlatformHealth();

  @async
  Uint8List? readSessionCheckpoint(String apiOrigin);

  @async
  void writeSessionCheckpoint(String apiOrigin, Uint8List checkpoint);

  @async
  void clearSessionCheckpoint(String apiOrigin);

  @async
  Uint8List? readPendingHandover(String apiOrigin, String accountId);

  @async
  void writePendingHandover(
    String apiOrigin,
    String accountId,
    Uint8List record,
  );

  @async
  void clearPendingHandover(String apiOrigin, String accountId);

  /// Gelöschte Konten, deren Daten noch vom Gerät müssen (Schlüsselbund).
  @async
  List<String> readPendingAccountRemovals();

  @async
  void addPendingAccountRemoval(String accountId);

  @async
  void removePendingAccountRemoval(String accountId);

  @async
  String? scanBarcode();

  @async
  PlatformCapturedImage? capturePhoto();

  @async
  PlatformCapturedImage? chooseImage();

  /// Wählt bis zu [limit] Bilder aus der Mediathek: JPEG, längste Seite
  /// höchstens 2048 px, je Bild höchstens 2 MB. Abbrechen liefert eine leere
  /// Auswahl.
  @async
  PlatformPickedImages chooseImages(int limit);

  /// Kodiert ein Fortschrittsfoto neu (JPEG, höchstens 2048 px, ohne
  /// Metadaten) und legt es atomar mit Schutzklasse „complete“ unter [path]
  /// ab. Fehlercodes: `unsupported_image`, `storage_full`, `device_locked`,
  /// `photo_write_failed`.
  @async
  void writeProgressPhoto(Uint8List bytes, String path);

  @async
  void performHaptic(String intent);

  @async
  bool requestNotificationPermission();

  @async
  void schedulePauseNotification(
    String workoutId,
    int generation,
    int targetAtUtcEpochMilliseconds,
    String soundId,
  );

  /// Spielt einen Timerton in der App (Vorschau und Ablauf im Vordergrund).
  /// Unbekannte IDs fallen auf den Standardton zurück.
  @async
  void playTimerSound(String soundId);

  /// Spielt einen Sound des Jahresrückblicks und löst den laufenden ab. Folgt
  /// dem Stummschalter; neben Timerton oder Ansage bleibt er aus.
  @async
  void playYearReviewSound(String soundId);

  @async
  void stopYearReviewSound();

  @async
  void cancelPauseNotifications(String workoutId);

  @async
  PlatformNotificationPermission notificationPermission();

  /// Neue Generation der Erinnerungen; Aufrufe mit älteren bleiben wirkungslos.
  @async
  int beginReminderSession();

  /// Ersetzt alle geplanten Erinnerungen. Zugestellte bleiben nur mit einer
  /// Id aus [keepDelivered]. Andere Mitteilungen bleiben unberührt.
  @async
  void replaceReminders(
    int generation,
    List<PlatformReminder> reminders,
    List<String> keepDelivered,
  );

  /// Beendet die Generation und entfernt alle Erinnerungen.
  @async
  void clearReminders(int generation);

  @async
  bool isHealthDataAvailable();

  /// Die einzige Health-Anfrage der App: ein Systemdialog für alle Typen,
  /// die die iPhone-App liest und schreibt (`GainerHealthTypes.swift`). Nur
  /// nach einer Nutzeraktion. Das Ergebnis meldet das Ende des Dialogs, nicht
  /// ob Lesen erlaubt wurde; HealthKit verrät das nicht.
  @async
  PlatformAuthorizationRequestResult requestHealthAuthorization();

  /// Ob [requestHealthAuthorization] noch etwas fragen würde; zeigt nie einen
  /// Dialog. Ohne Apple Health `false`.
  @async
  bool healthAuthorizationPending();

  @async
  List<PlatformBodyMassSample> readBodyMassSamples(
    int fromUtcEpochMilliseconds,
    int toUtcEpochMilliseconds,
  );

  /// Körperfett-Proben im Zeitraum, Wert in Prozent (0–100).
  @async
  List<PlatformBodyCompositionSample> readBodyFatPercentSamples(
    int fromUtcEpochMilliseconds,
    int toUtcEpochMilliseconds,
  );

  /// Proben der fettfreien Masse im Zeitraum, Wert in kg.
  @async
  List<PlatformBodyCompositionSample> readLeanBodyMassSamples(
    int fromUtcEpochMilliseconds,
    int toUtcEpochMilliseconds,
  );

  /// Taillenmessungen im Zeitraum, Wert in cm.
  @async
  List<PlatformWaistSample> readWaistSamples(
    int fromUtcEpochMilliseconds,
    int toUtcEpochMilliseconds,
  );

  /// Tagessumme der Schritte; null ohne Daten.
  @async
  int? readStepCount(int fromUtcEpochMilliseconds, int toUtcEpochMilliseconds);

  @async
  PlatformSleepWindow? readSleep(
    int fromUtcEpochMilliseconds,
    int toUtcEpochMilliseconds,
  );

  @async
  PlatformHealthWriteStatus writeBodyMass(
    double kilograms,
    int measuredAtUtcEpochMilliseconds,
    String syncIdentifier,
  );

  /// Schreibt Körperfett (Wert in Prozent 0–100) als Probe; dieselbe
  /// `syncIdentifier` ersetzt sie.
  @async
  PlatformHealthWriteStatus writeBodyFatPercent(
    double percent,
    int measuredAtUtcEpochMilliseconds,
    String syncIdentifier,
  );

  /// Schreibt fettfreie Masse in kg; dieselbe `syncIdentifier` ersetzt sie.
  @async
  PlatformHealthWriteStatus writeLeanBodyMass(
    double kilograms,
    int measuredAtUtcEpochMilliseconds,
    String syncIdentifier,
  );

  /// Schreibt die Taille in cm; dieselbe `syncIdentifier` ersetzt sie.
  @async
  PlatformHealthWriteStatus writeWaist(
    double centimeters,
    int measuredAtUtcEpochMilliseconds,
    String syncIdentifier,
  );

  /// Löscht Gainers Taille mit genau dieser Kennung; `false`, wenn es keine
  /// gibt.
  @async
  bool deleteWaist(String syncIdentifier);

  @async
  PlatformHealthWriteStatus writeSleep(
    int bedtimeUtcEpochMilliseconds,
    int wakeUtcEpochMilliseconds,
    String syncIdentifier,
  );

  @async
  PlatformWorkoutExportResult exportCompletedWorkout(
    PlatformCompletedWorkoutExport export,
  );

  @async
  void publishNeutralExtensionSnapshot(
    int schemaVersion,
    int generation,
    int updatedAtUtcEpochMilliseconds,
    List<String> availableRoutes,
  );

  @async
  void publishTodaySnapshot(PlatformTodaySnapshot snapshot);

  @async
  void clearExtensionSnapshot(int minimumGeneration, bool keepPendingRoute);

  @async
  bool startLiveActivity(PlatformLiveActivityState state);

  @async
  bool updateLiveActivity(PlatformLiveActivityState state);

  @async
  void endLiveActivity(String sessionId);

  @async
  void endAllLiveActivities();

  /// Liefert und leert die wartenden Befehle der Live-Aktivität (#1188).
  @async
  List<PlatformLiveSetCommand> takeLiveSetCommands();

  /// Ergebnis eines Befehls; ohne [confirmed] ist der Satz nicht gespeichert.
  @async
  void finishLiveSetCommand(String id, bool confirmed);

  /// Ob Live Activities für die App in den iOS-Einstellungen erlaubt sind.
  @async
  bool areLiveActivitiesEnabled();

  /// Öffnet die Einstellungen der App, z. B. um Live Activities einzuschalten.
  @async
  void openAppSettings();

  /// Erzwingt Hell oder Dunkel für alle Fenster der App, damit auch
  /// Share-Sheet, Kamera, Passkey- und Systemdialoge sowie die Tastatur
  /// folgen; `unspecified` folgt wieder iOS.
  @async
  void setInterfaceStyle(PlatformInterfaceStyle style);

  /// Öffnet das Teilen-Sheet für die Datei unter [path], z. B. für den
  /// Datenexport. Kehrt zurück, sobald das Sheet geschlossen ist.
  @async
  void shareFile(String path);

  /// Öffnet das Teilen-Sheet für die `https`-Adresse [url], z. B. einen
  /// Teilen-Link. Kehrt zurück, sobald das Sheet geschlossen ist; andere
  /// Schemata lehnt iOS mit `invalid_url` ab.
  @async
  void shareUrl(String url);

  /// Zeigt die `https`-Seite [url] in einem Safari-View-Controller über der
  /// App, z. B. die Datenschutzerklärung. Andere Schemata lehnt iOS mit
  /// `invalid_url` ab.
  @async
  void openExternalUrl(String url);

  /// Version der App aus `CFBundleShortVersionString` und `CFBundleVersion`,
  /// z. B. „1.4.0 (212)“; geht etwa mit Feedback an den Server.
  @async
  String appVersion();

  @async
  PlatformRoute? readPendingRoute();

  @async
  void clearPendingRoute();

  @async
  void retryPendingRoute();

  /// Zustand von Bluetooth und Gurt sowie Messwerte nach [afterSequence].
  @async
  PlatformHeartRateStatus readHeartRateStatus(int afterSequence);

  /// Sucht [durationMilliseconds] lang nach Pulsgurten; enthält schon verbundene.
  @async
  List<PlatformHeartRateSensor> scanHeartRateSensors(int durationMilliseconds);

  /// Verbindet und merkt den Gurt; verbindet nach Abbrüchen selbst neu.
  /// False, wenn der Gurt unbekannt ist.
  @async
  bool connectHeartRateSensor(String sensorId);

  /// Trennt und vergisst den gemerkten Gurt.
  @async
  void disconnectHeartRateSensor();

  /// Startet Puffer, Zonenalarm und ggf. Live Activity; ersetzt eine laufende Überwachung.
  @async
  void startCardioMonitoring(PlatformCardioMonitoringConfig config);

  /// Ändert Zielbereich und Optionen, ohne Puffer und Sequenzen zurückzusetzen.
  @async
  void updateCardioMonitoring(PlatformCardioMonitoringConfig config);

  /// Beendet Puffer, Alarm und Live Activity der Session.
  @async
  void stopCardioMonitoring(String sessionId);

  @async
  PlatformWorkoutExportResult exportCardioSession(PlatformCardioExport export);

  /// Status des Workout-Schreibrechts; zeigt nie einen Dialog.
  @async
  PlatformWorkoutWriteAccess workoutWriteAccess();

  /// Ob für den Cardio-Export (Workout, Puls, Distanz, Energie) noch ein
  /// Schreibrecht unbestimmt ist, etwa Puls bei schon erlaubtem Workout; zeigt
  /// nie einen Dialog.
  @async
  bool workoutSyncAuthorizationPending();

  /// Löscht Gainers eigenes Workout mit dieser Sync-Kennung samt zugeordneten
  /// Proben. `false`, wenn Apple Health keines (mehr) hat.
  @async
  bool deleteExportedWorkout(String syncIdentifier);

  /// Erstellt mit Face ID einen Passkey für die Domain [relyingPartyId].
  /// Null, wenn der Nutzer abbricht.
  @async
  PlatformPasskeyRegistration? createPasskey(
    String relyingPartyId,
    Uint8List challenge,
    Uint8List userId,
    String userName,
  );

  /// Meldet mit einem gespeicherten Passkey der Domain an. Null bei Abbruch
  /// oder wenn kein Passkey vorhanden ist.
  @async
  PlatformPasskeyAssertion? assertPasskey(
    String relyingPartyId,
    Uint8List challenge,
  );

  /// Öffnet [url] im Anmelde-Sheet des Systems (ASWebAuthenticationSession,
  /// teilt die Anmeldung mit Safari) und liefert die Rückleitung auf
  /// [callbackScheme]. Null, wenn der Nutzer abbricht.
  @async
  String? authenticateWebSession(String url, String callbackScheme);

  /// Startet das Diktat mit Spracherkennung nur auf dem Gerät. Fragt beim
  /// ersten Mal Mikrofon und Spracherkennung an.
  @async
  PlatformDictationState startDictation(String localeId);

  /// Aktueller Text und Zustand des Diktats.
  @async
  PlatformDictationState readDictation();

  /// Beendet die Aufnahme; der endgültige Text folgt über [readDictation].
  @async
  void stopDictation();

  /// Bricht das Diktat ab und verwirft den Text.
  @async
  void cancelDictation();

  /// Ob eine Apple Watch gekoppelt und die Gainer-Watch-App installiert ist.
  @async
  PlatformWatchAvailability readWatchAvailability();

  /// Startet die Watch-App mit einer Workout-Sitzung. [kind] ist `cardio`,
  /// `strength` oder `measurement`; [activityType] die Cardio-Sportart.
  /// False, wenn keine Uhr bereit ist.
  @async
  bool startWatchWorkout(String kind, String? activityType);

  /// Sendet den Zustand der laufenden Einheit an die Uhr; `idle` beendet
  /// dort die Workout-Sitzung.
  @async
  void updateWatchState(PlatformWatchState state);

  /// Liefert und leert die Befehle der Uhr, die noch nicht verarbeitet sind.
  @async
  List<PlatformWatchCommand> takeWatchCommands();

  /// Aufzeichnungen der Uhr im Eingang als JSON, je Datei ein Eintrag (#845).
  /// Sie bleiben bis [confirmWatchRecording] liegen.
  @async
  List<String> takeWatchRecordings();

  /// Löscht die Aufzeichnung [id] aus dem Eingang und bestätigt sie der Uhr,
  /// die sie dann löscht.
  @async
  void confirmWatchRecording(String id);

  /// Fragt die Standortfreigabe „Beim Verwenden“ an (Dialog nur, solange iOS
  /// noch nicht gefragt hat) und liefert danach den Stand wie
  /// [locationAuthorization].
  @async
  String requestLocationPermission();

  /// Stand der Standortfreigabe ohne Dialog: `notDetermined`, `denied`,
  /// `restricted`, `reducedAccuracy` (freigegeben ohne „Genauer Standort“),
  /// `whenInUse` oder `always`.
  @async
  String locationAuthorization();

  /// Startet die GPS-Aufzeichnung der Einheit; [activityType] ist der
  /// Wire-Name der Sportart. Gibt es schon einen Puffer derselben Einheit (Neustart
  /// der App), zeichnet der Recorder mit dessen Punkten weiter. [paused]
  /// startet in der Pause.
  @async
  void startGpsTrack(
    String sessionId,
    String activityType,
    int startedAtUtcEpochMilliseconds,
    bool paused,
  );

  /// Ab jetzt keine Punkte, bis [resumeGpsTrack].
  @async
  void pauseGpsTrack(String sessionId);

  @async
  void resumeGpsTrack(String sessionId);

  /// Beendet die Standortaktualisierung; der Puffer bleibt erhalten.
  @async
  void stopGpsTrack(String sessionId);

  /// Löscht den Puffer der Einheit.
  @async
  void discardGpsTrack(String sessionId);

  /// Stand der Aufzeichnung und die Punkte ab [fromIndex]. Für eine fremde
  /// [sessionId] liefert der Recorder die Punkte ihres Puffers, falls vorhanden.
  @async
  PlatformGpsTrackStatus readGpsTrack(String sessionId, int fromIndex);

  /// Spricht [text] wie die Cardio-Sprachansagen (andere Audiowiedergabe wird
  /// leiser), z. B. die Kilometeransage.
  @async
  void speakCardioAnnouncement(String text);

  /// Jüngster SDNN-Wert, der nach [sinceUtcEpochMilliseconds] endete.
  @async
  PlatformHeartRateVariability? readLatestHeartRateVariability(
    int sinceUtcEpochMilliseconds,
  );
}

@FlutterApi()
abstract class MobileRouteFlutterApi {
  @async
  void dispatchRoute(PlatformRoute route);
}

/// Meldet neue Befehle der Live-Aktivität; Dart holt sie mit
/// `takeLiveSetCommands`.
@FlutterApi()
abstract class MobileLiveSetFlutterApi {
  @async
  void liveSetCommandsAvailable();
}

/// Meldet neue Befehle der Uhr; Dart holt sie mit `takeWatchCommands`.
@FlutterApi()
abstract class MobileWatchFlutterApi {
  @async
  void watchCommandsAvailable();
}

/// Meldet neue Aufzeichnungen der Uhr im Eingang (#845); Dart holt sie mit
/// `takeWatchRecordings`.
@FlutterApi()
abstract class MobileWatchRecordingFlutterApi {
  @async
  void watchRecordingsAvailable();
}

/// Apple Watch für Gainer: gekoppelt, Watch-App installiert, gerade erreichbar.
class PlatformWatchAvailability {
  const PlatformWatchAvailability({
    required this.supported,
    required this.paired,
    required this.appInstalled,
    required this.reachable,
  });

  final bool supported;
  final bool paired;
  final bool appInstalled;
  final bool reachable;
}

/// Pulszone für die Anzeige auf der Uhr.
class PlatformWatchZone {
  const PlatformWatchZone({
    required this.number,
    required this.lowerBpm,
    required this.upperBpm,
  });

  final int number;
  final int lowerBpm;
  final int upperBpm;
}

/// Zustand der laufenden iPhone-Einheit, den die Uhr spiegelt.
class PlatformWatchState {
  const PlatformWatchState({
    required this.kind,
    required this.canCompleteSet,
    this.sessionId,
    this.title,
    this.startedAtUtcEpochMilliseconds,
    this.zones,
    this.exerciseName,
    this.setLabel,
    this.targetText,
    this.setId,
    this.restEndsAtUtcEpochMilliseconds,
    this.restRemainingSeconds,
    this.pausedAtUtcEpochMilliseconds,
    this.pausedSeconds,
    this.setPosition,
    this.setCount,
    this.setsDone,
    this.isWarmup,
    this.nextIsNewExercise,
    this.allSetsDone,
    this.hasSets,
    this.activeEnergyKcal,
    this.distanceMeters,
    this.setInput,
  });

  /// One of `idle`, `cardio`, `recovery`, `strength`, `measurement`.
  final String kind;
  final String? sessionId;
  final String? title;
  final int? startedAtUtcEpochMilliseconds;
  final List<PlatformWatchZone>? zones;
  final String? exerciseName;

  /// Satzposition, z. B. „Satz 2 von 4“.
  final String? setLabel;

  /// Zielwert aus den Vorwerten, z. B. „80 kg × 8“.
  final String? targetText;

  /// Nächster offener Satz; „Satz erledigt“ bezieht sich auf ihn.
  final String? setId;

  /// True, wenn Vorwerte den nächsten offenen Satz vollständig machen.
  final bool canCompleteSet;

  /// Ende des laufenden Pausentimers.
  final int? restEndsAtUtcEpochMilliseconds;

  /// Restzeit eines angehaltenen Pausentimers.
  final int? restRemainingSeconds;

  /// Beginn der offenen Pause einer Cardio-Einheit; null, solange sie läuft.
  final int? pausedAtUtcEpochMilliseconds;

  /// Summe der abgeschlossenen Cardio-Pausen in Sekunden; null = 0.
  final int? pausedSeconds;

  /// Position des offenen Satzes in seiner Übung (1-basiert) und Zahl ihrer
  /// Sätze.
  final int? setPosition;
  final int? setCount;

  /// Erfasst-Status jedes Satzes der aktuellen Übung in Satzreihenfolge.
  final List<bool>? setsDone;

  /// Der offene Satz ist ein Aufwärmsatz.
  final bool? isWarmup;

  /// Der offene Satz gehört zu einer anderen Übung als der zuletzt erledigte.
  final bool? nextIsNewExercise;

  /// Kein offener Satz mehr, mindestens einer erledigt.
  final bool? allSetsDone;

  /// Das Training hat mindestens einen Satz.
  final bool? hasSets;

  /// Gezählte Energie der Uhr in kcal, gerundet und gedrosselt.
  final double? activeEnergyKcal;

  /// Gemessene Distanz der Einheit in Metern, gerundet und gedrosselt.
  final double? distanceMeters;

  /// Werte-Eingabe mit der Krone für den nächsten offenen Satz (#832).
  final PlatformWatchSetInput? setInput;
}

/// Startwerte und Rahmen der Kronen-Eingabe für den nächsten offenen Satz.
class PlatformWatchSetInput {
  const PlatformWatchSetInput({
    required this.exerciseKind,
    required this.weightUnit,
    this.weightKg,
    this.repetitions,
    this.durationSeconds,
    this.distanceMeters,
    this.previousText,
    this.valuesChangedAtUtcEpochMilliseconds,
  });

  /// Wire-Wert der Übungsart, etwa `strength`, `duration` oder `carry`.
  final String exerciseKind;

  /// `kg` oder `lbs`.
  final String weightUnit;

  /// Startwerte: Wert am iPhone, Vorwert oder letzter erfasster Satz.
  final double? weightKg;
  final int? repetitions;

  /// Sekunden und Meter bei Übungen auf Zeit oder Strecke (#1189).
  final int? durationSeconds;
  final int? distanceMeters;

  /// Werte vom letzten Mal, etwa „80 × 8“; null ohne Vorwert.
  final String? previousText;

  /// Letzte Änderung eines Werts am iPhone; null ohne.
  final int? valuesChangedAtUtcEpochMilliseconds;
}

/// Befehl der Uhr: `completeSet`, `end`, `pause`, `resume`, `adjustRest` oder
/// `endRest` für die Einheit [sessionId].
class PlatformWatchCommand {
  const PlatformWatchCommand({
    required this.type,
    required this.sessionId,
    this.setId,
    this.deltaSeconds,
    this.weightKg,
    this.repetitions,
    this.durationSeconds,
    this.distanceMeters,
    this.editedAtUtcEpochMilliseconds,
  });

  final String type;
  final String sessionId;
  final String? setId;

  /// Verschiebung des Pausentimers in Sekunden für `adjustRest`.
  final int? deltaSeconds;

  /// Auf der Uhr gezeigte Werte für `completeSet` (#832); null bei einer Uhr
  /// ohne Krone.
  final double? weightKg;
  final int? repetitions;
  final int? durationSeconds;
  final int? distanceMeters;

  /// Zeitpunkt der letzten Drehung; null ohne Drehung.
  final int? editedAtUtcEpochMilliseconds;
}

/// Jüngster HRV-Wert (SDNN) aus Apple Health.
class PlatformHeartRateVariability {
  const PlatformHeartRateVariability({
    required this.sdnnMs,
    required this.endedAtUtcEpochMilliseconds,
  });

  final double sdnnMs;
  final int endedAtUtcEpochMilliseconds;
}
