import '../../../domain/models/body/body_measurement.dart';
import '../../../domain/models/training/training_schedule.dart' show LocalDay;
import '../../services/local/local_database.dart';
import '../../services/platform/platform_ports.dart' show WaistSample;
import '../body/body_measurement_repository.dart';
import '../body/waist_import_ledger.dart';
import 'health_auto_import_sync.dart';

/// Schalter „Taille automatisch übernehmen“ in den Installations-Metadaten.
class InstallationHealthWaistAutoImportSetting
    extends InstallationHealthAutoImportSetting {
  InstallationHealthWaistAutoImportSetting(LocalDatabase database)
    : super(database, key);

  static const key = 'health-waist-auto-import';
}

/// Taille aus Apple Health auf 0,1 cm gerundet; null außerhalb der Grenzen der
/// App, solche Messungen zählen nicht.
double? healthWaistCentimeters(double centimeters) {
  if (!centimeters.isFinite) return null;
  final rounded = (centimeters * 10).round() / 10;
  return BodyMeasure.waist.accepts(rounded) ? rounded : null;
}

/// Fasst fremde Taillenmessungen je lokalem Tag zusammen. Apple Health sichert
/// keine Reihenfolge zu; das Ergebnis hängt nicht von ihr ab.
List<HealthWaistCandidate> healthWaistCandidates(
  Iterable<WaistSample> foreign,
) {
  final byDay = <String, List<({WaistSample sample, double cm})>>{};
  for (final sample in foreign) {
    final cm = healthWaistCentimeters(sample.centimeters);
    if (cm == null) continue;
    final localDate = LocalDay.of(sample.measuredAtUtc.toLocal()).toIso();
    (byDay[localDate] ??= []).add((sample: sample, cm: cm));
  }
  return [
    for (final localDate in byDay.keys.toList()..sort())
      _candidate(localDate, byDay[localDate]!),
  ];
}

HealthWaistCandidate _candidate(
  String localDate,
  List<({WaistSample sample, double cm})> probes,
) {
  final latestAtUtc = probes
      .map((probe) => probe.sample.measuredAtUtc)
      .reduce((a, b) => b.isAfter(a) ? b : a);
  return (
    localDate: localDate,
    latest: [
      for (final (:sample, :cm) in probes)
        if (sample.measuredAtUtc.isAtSameMomentAs(latestAtUtc))
          (id: sample.uuid, cm: cm),
    ]..sort((a, b) => a.id.compareTo(b.id)),
    latestAtUtc: latestAtUtc,
    probeIds: {for (final probe in probes) probe.sample.uuid},
    valuesOfDay: {for (final probe in probes) probe.cm},
  );
}

/// Übernimmt Taillenmessungen anderer Quellen aus Apple Health in die
/// Körpermaße (#1217), je lokalem Tag die jüngste; Gainers eigene nie. Wann
/// ein Lauf startet und schreibt, regelt [HealthAutoImportSync]. Welche Taille
/// bleibt, entscheidet [BodyMeasurementRepository.autoImportWaist].
class HealthWaistSync extends HealthAutoImportSync<HealthWaistCandidate> {
  HealthWaistSync({
    required super.platform,
    required this.measurements,
    required super.authorization,
    required super.setting,
    super.clock,
    super.isActive,
  });

  /// Dieselbe Instanz wie im Formular, damit beide eine Warteschlange teilen.
  final BodyMeasurementRepository measurements;

  @override
  Future<int> importDays(
    List<HealthWaistCandidate> days, {
    required bool Function() mayWrite,
  }) => measurements.autoImportWaist(days, sessionGuard: mayWrite);

  @override
  Future<List<HealthWaistCandidate>> readDays() async {
    final now = clock();
    final fromUtc = LocalDay.of(now)
        .addDays(1 - HealthAutoImportSync.recentDays)
        .toDateTime()
        .toUtc();
    final toUtc = now.toUtc();
    final samples = await platform.readWaistSamples(
      fromUtc: fromUtc,
      toUtc: toUtc,
    );
    return healthWaistCandidates([
      for (final sample in samples)
        if (!sample.isFromGainer &&
            !sample.measuredAtUtc.isBefore(fromUtc) &&
            !sample.measuredAtUtc.isAfter(toUtc))
          sample,
    ]);
  }
}
