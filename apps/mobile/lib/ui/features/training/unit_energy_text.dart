import '../../../domain/models/german_number_format.dart';
import '../../../domain/models/training/unit_energy.dart';

/// Beschriftungen der Energie je Einheit (#820) für Cardio und Krafttraining.
abstract final class UnitEnergyText {
  /// Steht ohne Energie, wenn am Tag der Einheit kein Körpergewicht bekannt
  /// ist.
  static const missingWeight = 'Gewicht fehlt für die Schätzung';

  /// Ganze Kilokalorien mit Tausenderpunkt, z. B. „1.204“.
  static String number(double kcal) => formatGermanNumber(kcal, maxDecimals: 0);

  /// „≈ 295 kcal“ bei einer Schätzung, sonst „412 kcal“; null ohne Energie.
  static String? kcal(UnitEnergyValue energy) {
    final value = energy.energyKcal;
    if (value == null) return null;
    return '${energy.isEstimate ? '≈ ' : ''}${number(value)} kcal';
  }

  /// Herkunft für die Anzeige unter dem Wert.
  static String origin(UnitEnergyMethod method) => switch (method) {
    UnitEnergyMethod.manual => 'von Hand',
    UnitEnergyMethod.watch => 'Apple Watch',
    UnitEnergyMethod.imported => 'aus Apple Health',
    UnitEnergyMethod.power => 'aus Leistung geschätzt',
    UnitEnergyMethod.heartRate => 'aus Puls geschätzt',
    UnitEnergyMethod.speed => 'aus Tempo geschätzt',
    UnitEnergyMethod.met => 'aus Dauer und Gewicht geschätzt',
  };

  /// VoiceOver-Text des Werts: „etwa 295 Kilokalorien“ bzw. „412
  /// Kilokalorien“.
  static String? spoken(UnitEnergyValue energy) {
    final value = energy.energyKcal;
    if (value == null) return null;
    return '${energy.isEstimate ? 'etwa ' : ''}${number(value)} Kilokalorien';
  }
}
