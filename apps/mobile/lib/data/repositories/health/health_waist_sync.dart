import '../../../domain/models/body/body_measurement.dart';
import '../../../domain/models/training/training_schedule.dart' show LocalDay;
import '../../services/local/local_database.dart';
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
    final foreign = [
      for (final sample in samples)
        if (!sample.isFromGainer &&
            !sample.measuredAtUtc.isBefore(fromUtc) &&
            !sample.measuredAtUtc.isAfter(toUtc))
          if (healthWaistCentimeters(sample.centimeters) case final waistCm?)
            (sample: sample, waistCm: waistCm),
    ]..sort((a, b) => a.sample.measuredAtUtc.compareTo(b.sample.measuredAtUtc));
    final days = <String, HealthWaistCandidate>{};
    for (final (:sample, :waistCm) in foreign) {
      final localDate = LocalDay.of(sample.measuredAtUtc.toLocal()).toIso();
      final earlier = days[localDate];
      days[localDate] = (
        localDate: localDate,
        latestId: sample.uuid,
        latestCm: waistCm,
        latestAtUtc: sample.measuredAtUtc,
        probeIds: {...?earlier?.probeIds, sample.uuid},
        valuesOfDay: {...?earlier?.valuesOfDay, waistCm},
      );
    }
    return days.values.toList()
      ..sort((a, b) => a.localDate.compareTo(b.localDate));
  }
}
