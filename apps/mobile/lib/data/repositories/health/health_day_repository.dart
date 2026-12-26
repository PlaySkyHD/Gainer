import '../sync/fixed_day_repository.dart';

/// Werte je lokalem Tag aus Apple Health.
abstract class HealthDayRepository<T extends Object>
    extends FixedDayRepository<T> {
  HealthDayRepository({
    required super.store,
    required super.ids,
    required super.clock,
  });

  /// [incoming], fehlende Werte aus [stored].
  T merge(T incoming, T? stored);

  /// Speichert [incoming], wenn er vom gespeicherten Tag abweicht, und gibt
  /// zurück, ob gespeichert wurde.
  ///
  /// Ein null-Wert heißt „Apple Health hat nichts geliefert“ und überschreibt
  /// keinen gespeicherten Wert: Ein entzogenes Leserecht liefert leere Tage
  /// und darf synchronisierte Werte nicht löschen.
  Future<bool> save(T incoming) =>
      update(localDateOf(incoming), (stored) => merge(incoming, stored));
}
