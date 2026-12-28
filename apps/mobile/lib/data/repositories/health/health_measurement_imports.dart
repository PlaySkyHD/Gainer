import 'health_auto_import_sync.dart';
import 'health_waist_sync.dart';
import 'health_weight_sync.dart';
import 'waist_health_coordinator.dart';

/// Abgleich von Gewicht und Taille mit Apple Health für ein Konto. Verteilt
/// Vordergrundphasen, Pull und Laden an beide Übernahmen.
class HealthMeasurementImports {
  const HealthMeasurementImports({this.weight, this.waist, this.waistHealth});

  /// Automatische Übernahme des Gewichts in die Check-ins.
  final HealthWeightSync? weight;

  /// Automatische Übernahme der Taille in die Körpermaße.
  final HealthWaistSync? waist;

  /// Schreiben und Löschen der Taille in Apple Health.
  final WaistHealthCoordinator? waistHealth;

  List<HealthAutoImportSync<Object?>> get _syncs => [?weight, ?waist];

  void activate() {
    for (final sync in _syncs) {
      sync.activate();
    }
  }

  /// Merkt sich die Vordergrundphasen beim Start eines Pulls. Der Rückgabewert
  /// meldet seinen vollständigen Abschluss.
  Future<void> Function() beginPull() {
    final started = [for (final sync in _syncs) (sync, sync.foregroundPhase)];
    return () => Future.wait([
      for (final (sync, phase) in started) sync.onPullCompleted(phase),
    ]);
  }

  /// Startet Läufe, die in dieser Vordergrundphase noch ausstehen.
  Future<void> runIfDue() =>
      Future.wait([for (final sync in _syncs) sync.runIfDue()]);

  Future<void> dispose() async {
    for (final sync in _syncs) {
      await sync.dispose();
    }
  }
}
