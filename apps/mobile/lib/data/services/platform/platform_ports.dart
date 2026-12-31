import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;

import '../../../domain/models/appearance/appearance_settings.dart';
import '../../../domain/models/cardio/cardio_draft.dart';
import '../../../domain/models/cardio/cardio_pause.dart';
import '../../../domain/models/cardio/cardio_template.dart';
import '../../../domain/models/cardio/gps_track.dart';
import '../../../domain/models/reminders/reminder_plan.dart';
import '../../../domain/models/timer/rest_timer_state.dart';
import '../../../domain/models/training/unit_energy.dart';
import '../../../domain/models/training/watch_metrics.dart';
import '../../../domain/models/training/workout_heart_rate.dart';
import '../../../domain/models/widget/today_widget_snapshot.dart';
import 'generated/mobile_platform_api.dart';
import 'live_set_platform.dart';

abstract interface class CapturePlatform {
  Future<String?> scanBarcode();
  Future<CapturedImage?> capturePhoto();
  Future<CapturedImage?> chooseImage();
}

/// Auswahl mehrerer Bilder für den Screenshot-Import.
abstract interface class ScreenshotPicker {
  /// Bis zu [limit] Bilder in der Reihenfolge der Auswahl; leer, wenn der
  /// Nutzer abbricht.
  Future<PickedImages> chooseImages({required int limit});
}

/// [unreadable] zählt gewählte Bilder, die sich nicht lesen ließen.
typedef PickedImages = ({List<CapturedImage> images, int unreadable});

class CapturedImage {
  const CapturedImage({required this.bytes, required this.mimeType});

  final Uint8List bytes;
  final String mimeType;
}

abstract interface class SecureSessionPlatform {
  Future<Uint8List?> readCheckpoint(String apiOrigin);
  Future<void> writeCheckpoint(String apiOrigin, Uint8List checkpoint);
  Future<void> clearCheckpoint(String apiOrigin);
}

/// Löschaufträge im Schlüsselbund: gelöschte Konten, deren Daten noch auf dem
/// Gerät liegen, wenn die Installationsdatenbank den Auftrag nicht annimmt.
abstract interface class PendingRemovalPlatform {
  Future<List<String>> readPendingRemovals();
  Future<void> addPendingRemoval(String accountId);
  Future<void> removePendingRemoval(String accountId);
}

/// System passkey sheet with Face ID. Returns null when the user cancels.
abstract interface class PasskeyPlatform {
  Future<PlatformPasskeyRegistration?> createPasskey({
    required String relyingPartyId,
    required Uint8List challenge,
    required Uint8List userId,
    required String userName,
  });

  Future<PlatformPasskeyAssertion?> assertPasskey({
    required String relyingPartyId,
    required Uint8List challenge,
  });
}

abstract interface class TimerNotificationPlatform {
  Future<bool> requestPermission();
  Future<void> schedule({
    required String workoutId,
    required int generation,
    required DateTime targetAtUtc,
    required String soundId,
  });
  Future<void> cancel(String workoutId);
}

/// Erlaubnis für Mitteilungen in iOS.
enum NotificationPermission { notDetermined, denied, authorized }

/// Lokale Erinnerungen (`NativeReminders.swift`).
abstract interface class ReminderPlatform {
  /// Liest die Erlaubnis, ohne zu fragen.
  Future<NotificationPermission> permission();

  /// Fragt nur, solange iOS noch nie gefragt hat; sonst der geltende Stand.
  Future<bool> requestPermission();

  Future<void> openSettings();

  /// Neue Generation für ein geöffnetes Konto; ältere werden ungültig.
  Future<int> beginSession();

  /// Ersetzt alle Erinnerungen. Ohne Wirkung mit ungültiger [generation].
  Future<void> replaceAll({
    required int generation,
    required ReminderPlan plan,
  });

  /// Entfernt geplante und zugestellte Erinnerungen und macht [generation]
  /// ungültig. Ohne Wirkung, wenn schon eine neuere gilt.
  Future<void> clearAll({required int generation});
}

enum HapticIntent { commit, timerComplete, success }

abstract interface class HapticsPlatform {
  Future<void> perform(HapticIntent intent);
}

/// Die gemeinsame Apple-Health-Anfrage für alle Typen, die die iPhone-App liest
/// und schreibt (`ios/Shared/GainerHealthTypes.swift`). Nur
/// `HealthAuthorization` ruft sie auf.
abstract interface class HealthAuthorizationPlatform {
  /// Ob Apple Health auf dem Gerät verfügbar ist.
  Future<bool> isAvailable();

  /// Ob [requestHealthAuthorization] noch etwas fragen würde; zeigt nie einen
  /// Dialog. Ohne Apple Health `false`.
  Future<bool> healthAuthorizationPending();

  /// Ein Systemdialog für alle Typen. Endet, wenn der Dialog beantwortet ist
  /// oder nichts zu fragen war; verrät nicht, ob Lesen erlaubt wurde.
  Future<void> requestHealthAuthorization();
}

abstract interface class HealthPlatform implements HealthAuthorizationPlatform {
  @override
  Future<bool> isAvailable();
  Future<List<BodyMassSample>> readBodyMassSamples({
    required DateTime fromUtc,
    required DateTime toUtc,
  });
  Future<List<BodyCompositionSample>> readBodyFatPercentSamples({
    required DateTime fromUtc,
    required DateTime toUtc,
  });
  Future<List<BodyCompositionSample>> readLeanBodyMassSamples({
    required DateTime fromUtc,
    required DateTime toUtc,
  });

  /// Taillenmessungen im Zeitraum in cm, auch Gainers eigene.
  Future<List<WaistSample>> readWaistSamples({
    required DateTime fromUtc,
    required DateTime toUtc,
  });
  Future<int?> readStepCount({
    required DateTime fromUtc,
    required DateTime toUtc,
  });
  Future<HealthSleepWindow?> readSleep({
    required DateTime fromUtc,
    required DateTime toUtc,
  });
  Future<HealthWriteStatus> writeBodyMass({
    required double kilograms,
    required DateTime measuredAtUtc,
    required String syncIdentifier,
  });
  Future<HealthWriteStatus> writeBodyFatPercent({
    required double percent,
    required DateTime measuredAtUtc,
    required String syncIdentifier,
  });
  Future<HealthWriteStatus> writeLeanBodyMass({
    required double kilograms,
    required DateTime measuredAtUtc,
    required String syncIdentifier,
  });

  /// Schreibt die Taille; dieselbe [syncIdentifier] ersetzt sie.
  Future<HealthWriteStatus> writeWaist({
    required double centimeters,
    required DateTime measuredAtUtc,
    required String syncIdentifier,
  });

  /// Löscht Gainers Taille mit genau dieser [syncIdentifier]; `false`, wenn es
  /// keine gibt. Ohne Schreibrecht wirft es.
  Future<bool> deleteWaist(String syncIdentifier);
  Future<HealthWriteStatus> writeSleep({
    required DateTime bedtimeUtc,
    required DateTime wakeUtc,
    required String syncIdentifier,
  });
  Future<WorkoutExportReceipt> exportCompletedWorkout(
    CompletedWorkoutHealthExport workout,
  );
}

abstract interface class ExtensionSnapshotPlatform {
  Future<void> publish(NeutralExtensionSnapshot snapshot);

  /// Schreibt den Stand des Widgets „Heute“. Eine Generation, die nicht über
  /// der letzten Sperrgeneration liegt, wird abgewiesen.
  Future<void> publishToday(
    TodayWidgetSnapshot snapshot, {
    required int generation,
    required DateTime updatedAtUtc,
  });

  /// Sitzungsende: entfernt beide Stände und den vorgemerkten Einstieg und
  /// sperrt Generationen bis [minimumGeneration].
  Future<void> clear({required int minimumGeneration});

  /// Start ohne Konto: wie [clear], aber ein eben über Widget oder Kurzbefehl
  /// vorgemerkter Einstieg wartet weiter auf die Anmeldung.
  Future<void> clearWithoutSession({required int minimumGeneration});
}

abstract interface class LiveActivityPlatform {
  Future<bool> start({required LiveActivityState state});
  Future<bool> update({required LiveActivityState state});
  Future<void> end(String sessionId);
  Future<void> endAll();

  /// Ob Live Activities in den iOS-Einstellungen für die App erlaubt sind.
  Future<bool> isEnabled();

  /// Öffnet die Einstellungen der App.
  Future<void> openSettings();
}

enum HealthExportStatus { saved, alreadyPresent }

enum HealthWriteStatus { saved, alreadyPresent, notAuthorized }

/// Schlafanalyse einer Nacht aus Apple Health.
class HealthSleepWindow {
  const HealthSleepWindow({
    required this.bedtimeUtc,
    required this.wakeUtc,
    required this.asleepMinutes,
    required this.sourceName,
    this.fromGainer = false,
  });

  final DateTime bedtimeUtc;
  final DateTime wakeUtc;
  final int asleepMinutes;
  final String sourceName;

  /// Wahr, wenn nur Gainer-eigene Proben vorliegen.
  final bool fromGainer;
}

/// Körperfett (Prozent) oder fettfreie Masse (kg) aus Apple Health.
class BodyCompositionSample {
  const BodyCompositionSample({
    required this.measuredAtUtc,
    required this.value,
    this.sourceName = 'Waage',
    this.syncIdentifier,
  });

  final DateTime measuredAtUtc;
  final double value;
  final String sourceName;
  final String? syncIdentifier;

  /// Gainer hat die Probe selbst geschrieben.
  bool get isFromGainer =>
      (syncIdentifier?.startsWith(checkInSyncPrefix) ?? false) ||
      sourceName == 'Gainer';
}

class BodyMassSample {
  const BodyMassSample({
    required this.uuid,
    required this.measuredAtUtc,
    required this.weightKilograms,
    required this.sourceName,
    this.syncIdentifier,
  });

  final String uuid;
  final DateTime measuredAtUtc;
  final double weightKilograms;
  final String sourceName;

  /// `HKMetadataKeySyncIdentifier`; Gainer-Proben beginnen mit `gainer-checkin-`.
  final String? syncIdentifier;

  /// Gainer hat die Probe selbst geschrieben.
  bool get isFromGainer =>
      (syncIdentifier?.startsWith(checkInSyncPrefix) ?? false) ||
      sourceName == 'Gainer';
}

/// Taillenumfang in cm aus Apple Health.
class WaistSample {
  const WaistSample({
    required this.uuid,
    required this.measuredAtUtc,
    required this.centimeters,
    required this.sourceName,
    this.syncIdentifier,
  });

  final String uuid;
  final DateTime measuredAtUtc;
  final double centimeters;
  final String sourceName;
  final String? syncIdentifier;

  /// Gainer hat die Probe selbst geschrieben.
  bool get isFromGainer =>
      (syncIdentifier?.startsWith(checkInSyncPrefix) ?? false) ||
      sourceName == 'Gainer';
}

const checkInSyncPrefix = 'gainer-checkin-';

class CompletedWorkoutHealthExport {
  factory CompletedWorkoutHealthExport({
    required String accountId,
    required String workoutId,
    required String status,
    required int serverVersion,
    required DateTime startedAtUtc,
    required DateTime completedAtUtc,
    WorkoutHeartRate? heartRate,
    UnitEnergyValue energy = UnitEnergyValue.none,
  }) {
    if (status != 'completed' || serverVersion <= 0) {
      throw ArgumentError(
        'Health export requires a server-confirmed completed workout.',
      );
    }
    if (!startedAtUtc.isBefore(completedAtUtc)) {
      throw ArgumentError('Workout completion must be after its start.');
    }
    return CompletedWorkoutHealthExport._(
      accountId: accountId,
      workoutId: workoutId,
      serverVersion: serverVersion,
      startedAtUtc: startedAtUtc.toUtc(),
      completedAtUtc: completedAtUtc.toUtc(),
      heartRate: heartRate?.sanitized(),
      energy: energy,
    );
  }

  const CompletedWorkoutHealthExport._({
    required this.accountId,
    required this.workoutId,
    required this.serverVersion,
    required this.startedAtUtc,
    required this.completedAtUtc,
    this.heartRate,
    this.energy = UnitEnergyValue.none,
  });

  final String accountId;
  final String workoutId;
  final int serverVersion;
  final DateTime startedAtUtc;
  final DateTime completedAtUtc;

  /// Pulsreihe des Trainings (#804); null ohne Reihe.
  final WorkoutHeartRate? heartRate;

  /// Aktive Energie mit Herkunft (#820); ohne Energie leer.
  final UnitEnergyValue energy;
}

class WorkoutExportReceipt {
  const WorkoutExportReceipt({
    required this.status,
    required this.syncIdentifier,
    required this.syncVersion,
    this.routeSaved,
  });

  final HealthExportStatus status;
  final String syncIdentifier;
  final int syncVersion;

  /// Cardio mit Strecke (#823): Route in Apple Health gesichert (false ohne
  /// Route-Freigabe); null ohne Strecke.
  final bool? routeSaved;
}

/// Detailangaben der Live Activity. Nur bei ausdrücklicher Freigabe gesetzt.
/// Erfasste Ist-Werte gehören nie hierher; [targetText] ist nur der Zielwert des
/// nächsten Satzes aus dem Vorwert.
class LiveActivityDetail {
  const LiveActivityDetail({
    required this.title,
    required this.exerciseName,
    required this.setIndex,
    required this.setCount,
    this.exercise,
    this.targetText,
    this.controls,
  });

  final String title;
  final String exerciseName;
  final int setIndex;
  final int setCount;

  /// 1-basierte Position der Übung im Training und Zahl der Übungen.
  final ({int index, int count})? exercise;

  /// Zielwert des nächsten Satzes aus dem Vorwert, z. B. „Ziel 60 kg × 10“.
  final String? targetText;

  /// Bedienzeile (#1188); null, solange das Training keinen Satz hat.
  final LiveSetControls? controls;

  @override
  bool operator ==(Object other) =>
      other is LiveActivityDetail &&
      other.title == title &&
      other.exerciseName == exerciseName &&
      other.setIndex == setIndex &&
      other.setCount == setCount &&
      other.exercise == exercise &&
      other.targetText == targetText &&
      other.controls == controls;

  @override
  int get hashCode => Object.hash(
    title,
    exerciseName,
    setIndex,
    setCount,
    exercise,
    targetText,
    controls,
  );
}

/// Neutraler Zustand einer Trainings-Live-Activity. Er enthält keine Kontodaten
/// und Werte nur als Startwerte des nächsten Satzes ([LiveSetEntry]); die Restzeit leitet die Oberfläche
/// aus dem Zielzeitpunkt ab.
class LiveActivityState {
  const LiveActivityState({
    required this.sessionId,
    required this.timerPhase,
    required this.startedAtUtc,
    required this.staleAtUtc,
    this.timerTargetAtUtc,
    this.pausedRemainingSeconds,
    this.restDurationSeconds,
    this.detail,
  });

  /// Workout-ID; eine Activity je Training.
  final String sessionId;
  final RestTimerPhase timerPhase;
  final DateTime startedAtUtc;
  final DateTime staleAtUtc;

  /// Nur im Zustand laufender Pause.
  final DateTime? timerTargetAtUtc;

  /// Nur im Zustand pausierter Pause.
  final int? pausedRemainingSeconds;

  /// Dauer der aktuellen Pause (mindestens die Basisdauer); nur während einer
  /// laufenden oder pausierten Pause gesetzt, dient dem Fortschrittsbalken.
  final int? restDurationSeconds;

  /// Nur bei Detailfreigabe und vorhandenen Übungen.
  final LiveActivityDetail? detail;

  bool get expired => timerPhase == RestTimerPhase.expired;

  @override
  bool operator ==(Object other) =>
      other is LiveActivityState &&
      other.sessionId == sessionId &&
      other.timerPhase == timerPhase &&
      other.startedAtUtc == startedAtUtc &&
      other.staleAtUtc == staleAtUtc &&
      other.timerTargetAtUtc == timerTargetAtUtc &&
      other.pausedRemainingSeconds == pausedRemainingSeconds &&
      other.restDurationSeconds == restDurationSeconds &&
      other.detail == detail;

  @override
  int get hashCode => Object.hash(
    sessionId,
    timerPhase,
    startedAtUtc,
    staleAtUtc,
    timerTargetAtUtc,
    pausedRemainingSeconds,
    restDurationSeconds,
    detail,
  );
}

enum NativeAppRoute { training, checkIn, nutrition, overview, yearReview }

enum NativeRouteSource { widget, liveActivity, shortcut, notification }

class NativeAppRouteRequest {
  const NativeAppRouteRequest({
    required this.destination,
    required this.source,
    required this.createdAtUtc,
  });

  final NativeAppRoute destination;
  final NativeRouteSource source;
  final DateTime createdAtUtc;
}

abstract interface class NativeRouteConsumer {
  /// Returns true only after the current app session/account is loaded and active.
  Future<bool> hasActiveAccountSession();
  Future<void> onRouteRequested(NativeAppRouteRequest request);
}

class NeutralExtensionSnapshot {
  const NeutralExtensionSnapshot({
    required this.schemaVersion,
    required this.generation,
    required this.updatedAtUtc,
    required this.availableRoutes,
  });

  final int schemaVersion;
  final int generation;
  final DateTime updatedAtUtc;
  final Set<String> availableRoutes;
}

enum HeartRateBluetoothState {
  unknown,
  poweredOn,
  poweredOff,
  unauthorized,
  unsupported,
  resetting,
}

enum HeartRateConnectionState { idle, connecting, connected, reconnecting }

/// Zonenstatus der nativen Überwachung.
enum HeartRateZoneState { none, inZone, above, below, noSignal }

/// Grund, warum Bluetooth nicht nutzbar ist.
enum BluetoothProblem { poweredOff, unauthorized, unsupported }

/// Bluetooth ist aus, nicht erlaubt oder fehlt; die Oberfläche erklärt den
/// Grund und verweist in die Einstellungen.
class BluetoothUnavailableException implements Exception {
  const BluetoothUnavailableException(this.problem);

  final BluetoothProblem problem;

  @override
  String toString() => 'BluetoothUnavailableException($problem)';
}

class HeartRateSensor {
  const HeartRateSensor({
    required this.id,
    required this.name,
    required this.isConnected,
    this.signalStrength,
  });

  final String id;
  final String name;
  final bool isConnected;
  final int? signalStrength;
}

/// Konfiguration der nativen Überwachung (Puffer, Zonenalarm, Live Activity).
class HeartRateMonitoringConfig {
  const HeartRateMonitoringConfig({
    required this.sessionId,
    required this.title,
    required this.startedAtUtc,
    required this.soundId,
    this.zoneLowBpm,
    this.zoneHighBpm,
    this.warmupSeconds = 180,
    this.alertsEnabled = true,
    this.liveActivityEnabled = true,
    this.phases = const [],
    this.voiceEnabled = false,
    this.voiceIntervalMinutes = 0,
    this.pausedSeconds = 0,
    this.pausedAtUtc,
    this.targetDurationSeconds,
  });

  final String sessionId;
  final String title;
  final DateTime startedAtUtc;

  /// Summe der abgeschlossenen Pausen in Sekunden. Aktive Zeit = (jetzt bzw.
  /// [pausedAtUtc]) − Start − [pausedSeconds].
  final int pausedSeconds;

  /// Beginn der offenen Pause; null, solange die Einheit läuft. In der Pause
  /// schweigen Alarm und Ansagen, Phasen und Aufwärmen stehen still.
  final DateTime? pausedAtUtc;

  /// Zieldauer in aktiven Sekunden (#1186): Ist sie erreicht, meldet es die
  /// native Seite einmal, auch wenn die App ruht. Null ohne Zieldauer.
  final int? targetDurationSeconds;
  final String soundId;
  final int? zoneLowBpm;
  final int? zoneHighBpm;

  /// Alarmverzögerung und Wiederholung der nativen Zonenlogik.
  static const graceSeconds = 15;
  static const repeatSeconds = 60;
  final int warmupSeconds;
  final bool alertsEnabled;
  final bool liveActivityEnabled;

  /// Aufgelöste Phasen einer Vorlage; leer = ein fester Zielbereich.
  final List<CardioPhase> phases;

  /// Sprachansagen und Intervall der Zeitansage in Minuten (0 = aus).
  final bool voiceEnabled;
  final int voiceIntervalMinutes;

  @override
  bool operator ==(Object other) =>
      other is HeartRateMonitoringConfig &&
      other.sessionId == sessionId &&
      other.title == title &&
      other.startedAtUtc == startedAtUtc &&
      other.soundId == soundId &&
      other.zoneLowBpm == zoneLowBpm &&
      other.zoneHighBpm == zoneHighBpm &&
      other.warmupSeconds == warmupSeconds &&
      other.alertsEnabled == alertsEnabled &&
      other.liveActivityEnabled == liveActivityEnabled &&
      listEquals(other.phases, phases) &&
      other.voiceEnabled == voiceEnabled &&
      other.voiceIntervalMinutes == voiceIntervalMinutes &&
      other.pausedSeconds == pausedSeconds &&
      other.pausedAtUtc == pausedAtUtc &&
      other.targetDurationSeconds == targetDurationSeconds;

  @override
  int get hashCode => Object.hash(
    sessionId,
    title,
    startedAtUtc,
    soundId,
    zoneLowBpm,
    zoneHighBpm,
    warmupSeconds,
    alertsEnabled,
    liveActivityEnabled,
    Object.hashAll(phases),
    voiceEnabled,
    voiceIntervalMinutes,
    pausedSeconds,
    pausedAtUtc,
    targetDurationSeconds,
  );
}

class HeartRateStatus {
  const HeartRateStatus({
    this.bluetoothState = HeartRateBluetoothState.unknown,
    this.connectionState = HeartRateConnectionState.idle,
    this.lastSequence = 0,
    this.samples = const [],
    this.sensorId,
    this.sensorName,
    this.batteryPercent,
    this.latestBpm,
    this.latestAtUtc,
    this.monitoringSessionId,
    this.zoneState,
    this.liveActivityState,
    this.watchMetrics,
  });

  final HeartRateBluetoothState bluetoothState;
  final HeartRateConnectionState connectionState;
  final int lastSequence;

  /// Messwerte nach der angefragten Sequenz, aufsteigend.
  final List<CardioSample> samples;
  final String? sensorId;
  final String? sensorName;
  final int? batteryPercent;
  final int? latestBpm;
  final DateTime? latestAtUtc;

  /// Session der laufenden nativen Überwachung; null, wenn keine läuft.
  final String? monitoringSessionId;
  final HeartRateZoneState? zoneState;

  /// Live Activity der Überwachung; null ohne Überwachung mit Live Activity.
  final CardioLiveActivityState? liveActivityState;

  /// Jüngster Stand von Energie und Distanz der Apple Watch (#831); null ohne
  /// Stand. Gilt nur für die Einheit mit seiner Session-ID.
  final WatchMetricsReading? watchMetrics;
}

/// Zustand der Live Activity einer laufenden Cardio-Einheit.
enum CardioLiveActivityState {
  /// Die Activity läuft.
  running,

  /// Live Activities sind in den iOS-Einstellungen aus.
  disabled,

  /// Erlaubt, aber keine Activity (beim Start aus oder von iOS beendet).
  missing,

  /// Die Activity dieser Einheit lief und wurde entfernt, meist vom Nutzer
  /// weggewischt. Für diese Einheit nicht erneut starten.
  dismissed,
}

/// Pulsgurt und native Cardio-Überwachung. Bluetooth-Probleme melden sich als
/// [BluetoothUnavailableException].
abstract interface class HeartRatePlatform {
  Future<HeartRateStatus> readStatus(int afterSequence);
  Future<List<HeartRateSensor>> scan(Duration duration);

  /// False, wenn der Gurt unbekannt ist.
  Future<bool> connect(String sensorId);

  /// Trennt und vergisst den gemerkten Gurt.
  Future<void> disconnect();
  Future<void> startMonitoring(HeartRateMonitoringConfig config);
  Future<void> updateMonitoring(HeartRateMonitoringConfig config);
  Future<void> stopMonitoring(String sessionId);
}

/// Beendete Cardio-Einheit für den Export nach Apple Health.
class CardioHealthExport {
  const CardioHealthExport({
    required this.accountId,
    required this.sessionId,
    required this.syncVersion,
    required this.activityType,
    required this.startedAtUtc,
    required this.endedAtUtc,
    required this.sampleIntervalSeconds,
    required this.heartRateBpm,
    this.distanceKm,
    this.energyKcal,
    this.energyMethod,
    this.pauses = const [],
  });

  final String accountId;
  final String sessionId;
  final int syncVersion;
  final String activityType;
  final DateTime startedAtUtc;
  final DateTime endedAtUtc;
  final int sampleIntervalSeconds;
  final List<int> heartRateBpm;
  final double? distanceKm;
  final double? energyKcal;

  /// Herkunft der Energie (#820); null ohne Energie.
  final UnitEnergyMethod? energyMethod;

  /// Abgeschlossene Pausen; der Export schreibt dafür Pause- und
  /// Fortsetzen-Ereignisse, die Workout-Dauer ist die aktive Zeit.
  final List<CardioPause> pauses;
}

abstract interface class CardioHealthPlatform {
  /// Sichert die Einheit in Apple Health; mit [route] (#823) als Workout
  /// draußen mit Route.
  Future<WorkoutExportReceipt> exportCardioSession(
    CardioHealthExport export, {
    GpsTrack? route,
  });
}

/// Workout-Schreibrecht in Apple Health, ohne Dialog gelesen.
enum HealthWorkoutWriteAccess { notDetermined, denied, authorized }

/// Automatisches Sichern von Krafttraining und Cardio in Apple Health.
abstract interface class HealthWorkoutSyncPlatform {
  /// Liest das Schreibrecht für Workouts; zeigt nie einen Dialog.
  Future<HealthWorkoutWriteAccess> workoutWriteAccess();

  /// Ob für den Cardio-Export (Workout, Puls, Distanz, Energie) noch ein
  /// Schreibrecht unbestimmt ist, etwa Puls, wenn das Workout schon erlaubt
  /// ist. Die gemeinsame Anfrage enthält diese Typen. Zeigt nie einen Dialog.
  Future<bool> workoutSyncAuthorizationPending();

  /// Löscht Gainers eigenes Workout mit [syncIdentifier] samt zugeordneten
  /// Proben. `false`, wenn Apple Health keines (mehr) hat.
  Future<bool> deleteExportedWorkout(String syncIdentifier);
}

/// Erscheinungsbild der nativen Oberflächen (Spec 8.2): Hell und Dunkel
/// gelten auch für Share-Sheet, Kamera, Passkey- und Systemdialoge sowie die
/// Tastatur; Automatisch folgt wieder iOS.
abstract interface class AppearancePlatform {
  Future<void> setInterfaceStyle(AppearanceMode mode);
}

/// Anmelde-Sheet des Systems für OAuth (z. B. Strava).
/// iOS-Teilen-Sheet für eine Datei; kehrt zurück, wenn es geschlossen ist.
abstract interface class FileSharePlatform {
  Future<void> shareFile(String path);
}

/// Sounds des Jahresrückblicks; die Namen sind die IDs der nativen Seite.
enum YearReviewSound { step, count, impact, chord, finale }

/// Spielt die Sounds des Jahresrückblicks. Ein neuer löst den laufenden ab.
abstract interface class YearReviewSoundPlatform {
  Future<void> play(YearReviewSound sound);

  Future<void> stop();
}

/// iOS-Teilen-Sheet für eine `https`-Adresse, etwa einen Teilen-Link; kehrt
/// zurück, wenn es geschlossen ist. Wirft, wenn iOS die Adresse ablehnt.
abstract interface class UrlSharePlatform {
  Future<void> shareUrl(Uri url);
}

/// Zeigt eine `https`-Seite in einem Safari-View-Controller über der App.
/// Wirft, wenn iOS die URL ablehnt oder nicht zeigen kann.
abstract interface class ExternalUrlPlatform {
  Future<void> openExternalUrl(Uri url);
}

/// Version der installierten App, z. B. „1.4.0 (212)“.
abstract interface class AppVersionPlatform {
  /// Wirft, wenn die Plattform keine Version liefern kann.
  Future<String> appVersion();
}

abstract interface class WebAuthenticationPlatform {
  /// Rückleitung auf [callbackScheme]; null, wenn der Nutzer abbricht.
  Future<Uri?> authenticate(Uri url, {required String callbackScheme});
}

enum DictationStatus { idle, listening, finished, denied, unavailable, failed }

class DictationState {
  const DictationState({required this.status, required this.transcript});

  final DictationStatus status;
  final String transcript;
}

/// Diktat mit Spracherkennung auf dem Gerät. Den Text liefert [readDictation], bis der
/// Zustand nicht mehr [DictationStatus.listening] ist.
abstract interface class DictationPlatform {
  Future<DictationState> startDictation({required String localeId});
  Future<DictationState> readDictation();
  Future<void> stopDictation();
  Future<void> cancelDictation();
}
