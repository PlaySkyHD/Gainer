import '../../../domain/models/training/training_schedule.dart';
import '../body/body_repository.dart';
import 'check_in_health_coordinator.dart';

/// Übernimmt Körperfett und fettfreie Masse aus Apple Health (z. B. von einer
/// Körperfettwaage) in die Check-ins, ohne dass der Nutzer etwas tun muss.
///
/// Läuft wie der Schritte-Abgleich beim Öffnen der App, beim Zurückkehren und
/// nach dem Speichern eines Check-ins. Messungen, die bei geschlossener App
/// geschrieben wurden, kommen so beim nächsten Öffnen an. Je Tag gilt die
/// jüngste Messung, wie beim Gewicht. Werte landen nur in vorhandenen
/// Check-ins; für einen Tag ohne Check-in übernimmt sie das Speichern des
/// Check-ins ([syncDay]) oder ein späterer Abgleich.
///
/// Gespeicherte Werte haben Vorrang wie im Formular: Ein leeres Feld wird
/// gefüllt, ein gespeicherter Wert nur ersetzt, wenn er selbst eine Messung
/// des Tages aus Apple Health ist (eine neuere Messung gewinnt). Eine Eingabe,
/// die nicht in Apple Health steht, bleibt.
class HealthBodyCompositionSync {
  HealthBodyCompositionSync({
    required this.health,
    required this.body,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  /// Kalendertage, die [syncRecent] standardmäßig abgleicht, heute
  /// eingeschlossen. Deckt auch längere Pausen ohne geöffnete App ab.
  static const recentDays = 90;

  final CheckInHealthCoordinator health;
  final BodyRepository body;
  final DateTime Function() _clock;

  /// Gleicht die Check-ins der letzten [days] Tage einschließlich heute mit
  /// Apple Health ab. Liefert, wie viele Check-ins sich geändert haben.
  /// Wirft nie.
  Future<int> syncRecent({int days = recentDays}) async {
    final today = LocalDay.of(_clock());
    return _sync(
      fromLocalDate: today.addDays(1 - days).toIso(),
      toLocalDate: today.toIso(),
    );
  }

  /// Gleicht nur den Check-in von [localDate] ab, etwa direkt nach dem
  /// Speichern. Liefert true, wenn er sich geändert hat. Wirft nie.
  Future<bool> syncDay(String localDate) async =>
      await _sync(fromLocalDate: localDate, toLocalDate: localDate) > 0;

  Future<int> _sync({
    required String fromLocalDate,
    required String toLocalDate,
  }) async {
    var changed = 0;
    try {
      final measured = await health.readBodyComposition(
        fromLocalDate: fromLocalDate,
        toLocalDate: toLocalDate,
      );
      if (measured == null || measured.isEmpty) return 0;
      final snapshot = await body.read();
      for (final item in snapshot.checkIns) {
        final values = measured[item.value.localDate];
        if (values == null) continue;
        final fat = _replacement(
          values.bodyFatPercent,
          values.bodyFatValues,
          item.value.bodyFatPercent,
        );
        final lean = _replacement(
          values.leanBodyMassKg,
          values.leanBodyMassValues,
          item.value.leanBodyMassKg,
        );
        // Nichts zu tun: ohne Schreibversuch weiter. Sonst stünde jeder Tag
        // des Fensters bei jedem Laden in der Check-in-Warteschlange.
        if (fat == null && lean == null) continue;
        final updated = await body.updateBodyComposition(
          localDate: item.value.localDate,
          bodyFatPercent: fat,
          leanBodyMassKg: lean,
        );
        if (updated) changed++;
      }
    } catch (_) {
      // Der Abgleich ist eine Nachbesserung; Laden und Speichern laufen
      // trotzdem. Der nächste Abgleich versucht es erneut.
    }
    return changed;
  }

  /// Der Wert, der [stored] ersetzen soll, oder null, wenn alles bleibt.
  static double? _replacement(
    double? latest,
    Set<double> measured,
    double? stored,
  ) {
    if (latest == null) return null;
    if (stored == null) return latest;
    final rounded = (stored * 100).roundToDouble() / 100;
    if (rounded == latest) return null;
    return measured.contains(rounded) ? latest : null;
  }
}
