import '../../../domain/models/training/training_schedule.dart' show LocalDay;
import '../../services/local/local_database.dart';
import '../body/body_repository.dart';
import 'health_auto_import_sync.dart';

/// Schalter „Gewicht automatisch übernehmen“ in den Installations-Metadaten.
class InstallationHealthWeightAutoImportSetting
    extends InstallationHealthAutoImportSetting {
  InstallationHealthWeightAutoImportSetting(LocalDatabase database)
    : super(database, key);

  static const key = 'health-weight-auto-import';
}

/// Übernimmt Gewichtsmessungen aus Apple Health (etwa von einer Waage)
/// automatisch in die Check-ins; wann ein Lauf startet und schreibt, regelt
/// [HealthAutoImportSync]. Ein ohne Pull lokal angelegter Check-in würde beim
/// Pull einen von Hand eingegebenen Server-Check-in desselben Tages
/// überschreiben.
///
/// Je lokalem Tag gilt die jüngste Messung fremder Quellen, eigene
/// Gainer-Proben nie. Die Konfliktregel („Eingabe behalten“) und das
/// Proben-Ledger liegen in [BodyRepository.autoImportHealthWeights].
class HealthWeightSync extends HealthAutoImportSync<HealthWeightCandidate> {
  HealthWeightSync({
    required super.platform,
    required this.body,
    required super.authorization,
    required super.setting,
    super.clock,
    super.isActive,
  });

  final BodyRepository body;

  @override
  Future<int> importDays(
    List<HealthWeightCandidate> days, {
    required bool Function() mayWrite,
  }) => body.autoImportHealthWeights(days, sessionGuard: mayWrite);

  /// Jüngste fremde Messung je lokalem Tag und alle fremden Werte des Tages
  /// (gerundet), ältester Tag zuerst.
  @override
  Future<List<HealthWeightCandidate>> readDays() async {
    final now = clock();
    final from = LocalDay.of(now)
        .addDays(1 - HealthAutoImportSync.recentDays)
        .toDateTime();
    final fromUtc = from.toUtc();
    final toUtc = now.toUtc();
    final samples = await platform.readBodyMassSamples(
      fromUtc: fromUtc,
      toUtc: toUtc,
    );
    final foreign = [
      for (final sample in samples)
        if (!sample.isFromGainer &&
            sample.weightKilograms.isFinite &&
            sample.weightKilograms > 0 &&
            !sample.measuredAtUtc.toUtc().isBefore(fromUtc) &&
            !sample.measuredAtUtc.toUtc().isAfter(toUtc))
          sample,
    ]..sort((a, b) => a.measuredAtUtc.compareTo(b.measuredAtUtc));
    final days = <String, HealthWeightCandidate>{};
    for (final sample in foreign) {
      final localDate = LocalDay.of(sample.measuredAtUtc.toLocal()).toIso();
      final value = BodyRepository.healthWeightKey(sample.weightKilograms);
      days[localDate] = (
        probeId: sample.uuid,
        localDate: localDate,
        weightKg: sample.weightKilograms,
        healthValuesOfDay: {...?days[localDate]?.healthValuesOfDay, value},
      );
    }
    return days.values.toList()
      ..sort((a, b) => a.localDate.compareTo(b.localDate));
  }
}
