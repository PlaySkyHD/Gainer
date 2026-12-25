import 'package:flutter/cupertino.dart';

import '../../../domain/models/health/recovery_baseline.dart';
import '../../../domain/models/training/training_analysis.dart'
    show formatSleepDuration;
import '../../core/components/components.dart';

/// Gruppe „Erholung“ im Check-in-Tab: Schlaf, Ruhepuls und HRV von heute, je
/// Zeile einzeln mit dem eigenen Schnitt verglichen. Ein Wert ohne Daten in den
/// letzten 28 Tagen fehlt; einen gemeinsamen Wert gibt es bewusst nicht.
class RecoverySection extends StatelessWidget {
  const RecoverySection({required this.assessment, super.key});

  final RecoveryAssessment assessment;

  /// Ob es etwas zu zeigen gibt.
  static bool hasData(RecoveryAssessment assessment) =>
      assessment.sleep.hasData ||
      assessment.restingHeartRate.hasData ||
      assessment.hrvSdnn.hasData;

  @override
  Widget build(BuildContext context) => GainerGroupedSection(
    header: 'Erholung',
    footer:
        'Verglichen mit deinen $recoveryWindowDays Tagen davor. Keine '
        'medizinische Bewertung.',
    children: [
      for (final (title, comparison, unit) in [
        ('Schlaf', assessment.sleep, _RecoveryUnit.sleep),
        ('Ruhepuls', assessment.restingHeartRate, _RecoveryUnit.heartRate),
        ('HRV (SDNN, Apple Watch)', assessment.hrvSdnn, _RecoveryUnit.hrv),
      ])
        if (comparison.hasData)
          GainerListRow(
            key: ValueKey('recovery-${unit.name}'),
            title: title,
            subtitle: _comparisonText(comparison, unit),
            value: switch (comparison.value) {
              final value? => unit.format(value),
              null => '–',
            },
          ),
    ],
  );
}

enum _RecoveryUnit {
  sleep,
  heartRate,
  hrv;

  /// Wert mit Einheit: „7 h 18 min“, „62 bpm“, „38 ms“.
  String format(int value) => switch (this) {
    sleep => formatSleepDuration(value),
    heartRate => '$value bpm',
    hrv => '$value ms',
  };

  /// Abstand zum Schnitt; beim Ruhepuls steht die Einheit nur am Schnitt.
  String formatDifference(int value) =>
      this == heartRate ? '$value' : format(value);
}

String _comparisonText(RecoveryComparison comparison, _RecoveryUnit unit) {
  final average = unit.format(comparison.average ?? 0);
  final distance = unit.formatDifference((comparison.difference ?? 0).abs());
  return switch (comparison.status) {
    RecoveryStatus.noValue => 'heute noch kein Wert',
    RecoveryStatus.insufficientData =>
      'Vergleich ab $recoveryMinimumDays Tagen, bisher '
          '${comparison.observedDays}',
    RecoveryStatus.withinUsual => 'im üblichen Bereich (Schnitt $average)',
    RecoveryStatus.aboveAverage => '$distance über deinem Schnitt ($average)',
    RecoveryStatus.belowAverage => '$distance unter deinem Schnitt ($average)',
  };
}
