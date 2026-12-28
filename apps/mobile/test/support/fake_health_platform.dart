import 'package:gainer_mobile/data/repositories/health/health_auto_import_sync.dart';
import 'package:gainer_mobile/data/repositories/health/waist_health_coordinator.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';

/// Konfigurierbarer Health-Fake; Tests überschreiben nur, was sie brauchen.
class FakeHealthPlatform implements HealthPlatform {
  bool available = true;
  List<BodyMassSample> bodyMass = const [];
  List<BodyCompositionSample> bodyFat = const [];
  List<BodyCompositionSample> leanBodyMass = const [];

  /// Wirft nur beim Lesen von Körperfett bzw. fettfreier Masse, wenn gesetzt.
  Object? bodyCompositionReadError;

  /// Hält die Körperfett-Antwort zurück, bis das Future abgeschlossen ist.
  Future<void>? bodyCompositionGate;
  int? steps;

  /// Schritte je Tag nach Beginn des Lesefensters; ersetzt [steps].
  int? Function(DateTime fromUtc)? stepsFor;
  HealthSleepWindow? sleep;

  /// Ob die gemeinsame Health-Anfrage noch etwas fragen würde; die Anfrage
  /// setzt es zurück.
  bool authorizationPending = true;

  /// Hält die gemeinsame Anfrage zurück, bis das Future abgeschlossen ist.
  Future<void>? healthAuthorizationGate;

  /// Wirft beim jeweiligen Aufruf, wenn gesetzt.
  Object? healthAuthorizationError;
  Object? readError;
  Object? writeError;

  HealthWriteStatus writeResult = HealthWriteStatus.saved;

  /// Wie oft die gemeinsame Anfrage einen Dialog gezeigt hätte.
  int healthAuthorizationRequests = 0;

  /// Hält die Gewichts-Antwort zurück, bis das Future abgeschlossen ist.
  Future<void>? bodyMassGate;
  final List<({DateTime from, DateTime to})> bodyMassReads = [];
  final List<({DateTime from, DateTime to})> stepReads = [];
  final List<({DateTime from, DateTime to})> sleepReads = [];
  final List<({DateTime from, DateTime to})> bodyCompositionReads = [];
  final List<({double kg, DateTime at, String id})> bodyMassWrites = [];
  final List<({double percent, DateTime at, String id})> bodyFatWrites = [];
  final List<({double kg, DateTime at, String id})> leanBodyMassWrites = [];
  final List<({DateTime bed, DateTime wake, String id})> sleepWrites = [];

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<bool> healthAuthorizationPending() async =>
      available && authorizationPending;

  @override
  Future<void> requestHealthAuthorization() async {
    healthAuthorizationRequests++;
    await healthAuthorizationGate;
    if (healthAuthorizationError != null) throw healthAuthorizationError!;
    authorizationPending = false;
  }

  @override
  Future<List<BodyMassSample>> readBodyMassSamples({
    required DateTime fromUtc,
    required DateTime toUtc,
  }) async {
    bodyMassReads.add((from: fromUtc, to: toUtc));
    await bodyMassGate;
    if (readError != null) throw readError!;
    return bodyMass;
  }

  @override
  Future<List<BodyCompositionSample>> readBodyFatPercentSamples({
    required DateTime fromUtc,
    required DateTime toUtc,
  }) async {
    bodyCompositionReads.add((from: fromUtc, to: toUtc));
    await bodyCompositionGate;
    if (bodyCompositionReadError != null) throw bodyCompositionReadError!;
    return bodyFat;
  }

  @override
  Future<List<BodyCompositionSample>> readLeanBodyMassSamples({
    required DateTime fromUtc,
    required DateTime toUtc,
  }) async {
    await bodyCompositionGate;
    if (bodyCompositionReadError != null) throw bodyCompositionReadError!;
    return leanBodyMass;
  }

  /// Taille in Apple Health; [writeWaist] ersetzt darin wie HealthKit die
  /// Probe derselben Kennung.
  List<WaistSample> waist = const [];

  /// Wirft beim Lesen bzw. Löschen der Taille, wenn gesetzt.
  Object? waistReadError;
  Object? waistDeleteError;

  /// Hält die Taillen-Antwort zurück, bis das Future abgeschlossen ist.
  Future<void>? waistGate;
  int waistReads = 0;
  final List<({double cm, DateTime at, String id})> waistWrites = [];
  final List<String> waistDeletes = [];

  @override
  Future<List<WaistSample>> readWaistSamples({
    required DateTime fromUtc,
    required DateTime toUtc,
  }) async {
    waistReads++;
    await waistGate;
    if (waistReadError != null) throw waistReadError!;
    return [
      for (final sample in waist)
        if (!sample.measuredAtUtc.isBefore(fromUtc) &&
            !sample.measuredAtUtc.isAfter(toUtc))
          sample,
    ];
  }

  @override
  Future<HealthWriteStatus> writeWaist({
    required double centimeters,
    required DateTime measuredAtUtc,
    required String syncIdentifier,
  }) async {
    if (writeError != null) throw writeError!;
    waistWrites.add((cm: centimeters, at: measuredAtUtc, id: syncIdentifier));
    waist = [
      for (final sample in waist)
        if (sample.syncIdentifier != syncIdentifier) sample,
      WaistSample(
        uuid: 'gainer-${waistWrites.length}',
        measuredAtUtc: measuredAtUtc,
        centimeters: centimeters,
        sourceName: 'Gainer',
        syncIdentifier: syncIdentifier,
      ),
    ];
    return writeResult;
  }

  @override
  Future<bool> deleteWaist(String syncIdentifier) async {
    if (waistDeleteError != null) throw waistDeleteError!;
    waistDeletes.add(syncIdentifier);
    final before = waist.length;
    waist = [
      for (final sample in waist)
        if (sample.syncIdentifier != syncIdentifier) sample,
    ];
    return waist.length < before;
  }

  @override
  Future<int?> readStepCount({
    required DateTime fromUtc,
    required DateTime toUtc,
  }) async {
    stepReads.add((from: fromUtc, to: toUtc));
    if (readError != null) throw readError!;
    return stepsFor?.call(fromUtc) ?? steps;
  }

  @override
  Future<HealthSleepWindow?> readSleep({
    required DateTime fromUtc,
    required DateTime toUtc,
  }) async {
    sleepReads.add((from: fromUtc, to: toUtc));
    if (readError != null) throw readError!;
    return sleep;
  }

  @override
  Future<HealthWriteStatus> writeBodyMass({
    required double kilograms,
    required DateTime measuredAtUtc,
    required String syncIdentifier,
  }) async {
    if (writeError != null) throw writeError!;
    bodyMassWrites.add((kg: kilograms, at: measuredAtUtc, id: syncIdentifier));
    return writeResult;
  }

  @override
  Future<HealthWriteStatus> writeBodyFatPercent({
    required double percent,
    required DateTime measuredAtUtc,
    required String syncIdentifier,
  }) async {
    if (writeError != null) throw writeError!;
    bodyFatWrites.add((
      percent: percent,
      at: measuredAtUtc,
      id: syncIdentifier,
    ));
    return writeResult;
  }

  @override
  Future<HealthWriteStatus> writeLeanBodyMass({
    required double kilograms,
    required DateTime measuredAtUtc,
    required String syncIdentifier,
  }) async {
    if (writeError != null) throw writeError!;
    leanBodyMassWrites.add((
      kg: kilograms,
      at: measuredAtUtc,
      id: syncIdentifier,
    ));
    return writeResult;
  }

  @override
  Future<HealthWriteStatus> writeSleep({
    required DateTime bedtimeUtc,
    required DateTime wakeUtc,
    required String syncIdentifier,
  }) async {
    if (writeError != null) throw writeError!;
    sleepWrites.add((bed: bedtimeUtc, wake: wakeUtc, id: syncIdentifier));
    return writeResult;
  }

  @override
  Future<WorkoutExportReceipt> exportCompletedWorkout(
    CompletedWorkoutHealthExport workout,
  ) async => const WorkoutExportReceipt(
    status: HealthExportStatus.saved,
    syncIdentifier: 'health-workout-id',
    syncVersion: 1,
  );
}

/// Eine Körperfett- oder Fettfreie-Masse-Probe für [FakeHealthBodyComposition].
typedef TaggedBodyCompositionSample = ({
  bool isBodyFat,
  BodyCompositionSample sample,
});

/// Setzt Körperfett- und Fettfreie-Masse-Proben aus einer gemeinsamen Liste.
extension FakeHealthBodyComposition on FakeHealthPlatform {
  set bodyComposition(List<TaggedBodyCompositionSample> items) {
    bodyFat = [
      for (final item in items)
        if (item.isBodyFat) item.sample,
    ];
    leanBodyMass = [
      for (final item in items)
        if (!item.isBodyFat) item.sample,
    ];
  }
}

/// Körperfett-Probe einer Waage zum lokalen Zeitpunkt [at].
TaggedBodyCompositionSample scaleBodyFat(DateTime at, double percent) => (
  isBodyFat: true,
  sample: BodyCompositionSample(
    measuredAtUtc: at.toUtc(),
    value: percent,
    sourceName: 'RENPHO Health',
  ),
);

/// Fettfreie-Masse-Probe einer Waage zum lokalen Zeitpunkt [at].
TaggedBodyCompositionSample scaleLeanBodyMass(DateTime at, double kg) => (
  isBodyFat: false,
  sample: BodyCompositionSample(
    measuredAtUtc: at.toUtc(),
    value: kg,
    sourceName: 'RENPHO Health',
  ),
);

/// Gemerkte Auswahl beim Löschen der Taille im Speicher.
class MemoryHealthWaistDeleteSetting implements HealthWaistDeleteSetting {
  HealthWaistDelete choice = HealthWaistDelete.ask;

  /// Wirft beim Lesen, wenn gesetzt.
  Object? readError;

  @override
  Future<HealthWaistDelete> read() async {
    if (readError case final error?) throw error;
    return choice;
  }

  @override
  Future<void> write(HealthWaistDelete value) async => choice = value;
}

/// Schalter einer automatischen Übernahme im Speicher; Standard an.
class MemoryHealthWeightAutoImportSetting implements HealthAutoImportSetting {
  bool enabled = true;

  /// Wirft beim Speichern, wenn gesetzt; der Wert bleibt dann unverändert.
  Object? saveError;

  @override
  Future<bool> isEnabled() async => enabled;

  @override
  Future<void> setEnabled(bool value) async {
    if (saveError case final error?) throw error;
    enabled = value;
  }
}

/// Meldet [sync] einen vollständigen Pull wie `AccountScope`, während Apple
/// Health nicht verfügbar ist: Der Lauf des Pulls liest nichts, und das
/// nächste Laden von Kalender oder Körper-Tab (`runIfDue`) übernimmt.
Future<void> markWeightPulled(
  HealthAutoImportSync<Object?> sync,
  FakeHealthPlatform health,
) async {
  final available = health.available;
  health.available = false;
  await sync.onPullCompleted(sync.foregroundPhase);
  health.available = available;
}
