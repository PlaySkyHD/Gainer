import 'package:flutter/foundation.dart';

import '../../../../data/repositories/body/body_measurement_repository.dart';
import '../../../../domain/models/body/body_measurement.dart';

/// Körpermaße des Kontos für den Check-in-Tab, die Seite „Körpermaße“ und die
/// Verläufe. Ein Tag ohne Werte ist eine gelöschte Messung und fehlt hier.
class BodyMeasurementsViewModel extends ChangeNotifier {
  BodyMeasurementsViewModel(this.repository);

  final BodyMeasurementRepository repository;

  /// Messungen, älteste zuerst; null, solange nie geladen.
  List<BodyMeasurementDay>? days;
  bool isLoading = false;
  bool loadFailed = false;
  bool _disposed = false;

  /// Zählt Laden und Löschen, damit eine überholte Antwort nichts ersetzt.
  int _generation = 0;

  Future<void> load() async {
    final generation = ++_generation;
    isLoading = true;
    _notify();
    try {
      final loaded =
          (await repository.readAll()).where((day) => !day.isEmpty).toList()
            ..sort((a, b) => a.localDate.compareTo(b.localDate));
      if (_disposed || generation != _generation) return;
      days = List.unmodifiable(loaded);
      loadFailed = false;
    } on Object {
      if (_disposed || generation != _generation) return;
      loadFailed = true;
    }
    isLoading = false;
    _notify();
  }

  BodyMeasurementDay? dayOf(String localDate) =>
      days?.where((day) => day.localDate == localDate).firstOrNull;

  /// Gemessene Maße in fester Reihenfolge, auf Wunsch erst ab [from].
  List<BodyMeasureSeries> series({String? from}) => [
    for (final measure in BodyMeasure.values) ?seriesOf(measure, from: from),
  ];

  BodyMeasureSeries? seriesOf(BodyMeasure measure, {String? from}) =>
      BodyMeasureSeries.of(
        measure,
        (days ?? const []).where(
          (day) => from == null || day.localDate.compareTo(from) >= 0,
        ),
      );

  /// Letzter Wert von [measure] vor [localDate], als Vorwert im Formular.
  double? valueBefore(BodyMeasure measure, String localDate) =>
      BodyMeasureSeries.of(
        measure,
        (days ?? const []).where(
          (day) => day.localDate.compareTo(localDate) < 0,
        ),
      )?.latest.centimeters;

  /// Speichert nur die genannten Maße; false, wenn das Speichern scheitert.
  Future<bool> save(String localDate, Map<BodyMeasure, double?> changes) async {
    try {
      await repository.change(localDate, changes);
    } on Object {
      return false;
    }
    await load();
    return true;
  }

  /// Löscht die Messung eines Tages. Die Zeile verschwindet sofort; scheitert
  /// das Speichern, kommt sie zurück und das Ergebnis ist false.
  Future<bool> delete(String localDate) {
    _generation++;
    days = List.unmodifiable([
      for (final day in days ?? const <BodyMeasurementDay>[])
        if (day.localDate != localDate) day,
    ]);
    _notify();
    return save(localDate, {
      for (final measure in BodyMeasure.values) measure: null,
    }).then((saved) async {
      if (!saved) await load();
      return saved;
    });
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
