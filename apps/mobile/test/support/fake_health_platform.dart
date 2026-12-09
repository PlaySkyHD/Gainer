import 'package:gainer_mobile/data/repositories/health/health_weight_sync.dart';
import 'package:gainer_mobile/data/services/platform/generated/mobile_platform_api.dart';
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

  /// Wirft beim jeweiligen Aufruf, wenn gesetzt.
  Object? checkInAuthorizationError;
  Object? readError;
  Object? writeError;

  HealthWriteStatus writeResult = HealthWriteStatus.saved;
  int checkInAuthorizations = 0;
  int bodyMassReadAuthorizations = 0;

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
  Future<PlatformAuthorizationRequestResult>
  requestBodyMassReadAuthorization() async {
    bodyMassReadAuthorizations++;
    return PlatformAuthorizationRequestResult.requestCompleted;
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

  @override
  Future<PlatformAuthorizationRequestResult>
  requestCheckInAuthorization() async {
    checkInAuthorizations++;
    if (checkInAuthorizationError != null) throw checkInAuthorizationError!;
    return PlatformAuthorizationRequestResult.requestCompleted;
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
  Future<PlatformAuthorizationRequestResult>
  requestWorkoutWriteAuthorization() async =>
      PlatformAuthorizationRequestResult.requestCompleted;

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

/// Schalter „Gewicht automatisch übernehmen“ im Speicher; Standard an.
class MemoryHealthWeightAutoImportSetting
    implements HealthWeightAutoImportSetting {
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
  HealthWeightSync sync,
  FakeHealthPlatform health,
) async {
  final available = health.available;
  health.available = false;
  await sync.onPullCompleted(sync.foregroundPhase);
  health.available = available;
}
