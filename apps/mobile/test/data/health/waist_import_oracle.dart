import 'dart:math';

/// Eine fremde Messung im Modell. Jeder Wert kommt nur einmal vor und steht
/// damit für seine Messung.
typedef OracleTape = ({String id, double cm, int hour});

/// Unabhängiges Soll zur Entscheidungstabelle aus #1217: merkt sich Messungen
/// statt Ledger-Feldern und kennt den Code der Übernahme nicht.
class WaistImportOracle {
  final stored = <String, double?>{};
  final _seen = <String>{};
  final _adopted = <String, OracleTape>{};

  /// Ein Lauf über die sichtbaren Messungen je Tag, in beliebiger Reihenfolge.
  void run(Map<String, List<OracleTape>> visible) {
    visible.forEach(_runDay);
    for (final tapes in visible.values) {
      _seen.addAll(tapes.map((tape) => tape.id));
    }
  }

  void _runDay(String day, List<OracleTape> tapes) {
    final hour = tapes.map((tape) => tape.hour).reduce(max);
    final latest = tapes.where((tape) => tape.hour == hour).toList();
    final unseen = latest.where((tape) => !_seen.contains(tape.id)).toList();
    final current = stored[day];
    if (unseen.isNotEmpty &&
        !unseen.any((tape) => tape.cm == current) &&
        _yields(day, tapes, hour)) {
      // Kamen mehrere zeitgleiche auf einmal, gilt die größte Kennung.
      stored[day] = unseen
          .reduce((a, b) => b.id.compareTo(a.id) > 0 ? b : a)
          .cm;
    }
    final adopted = latest.where((tape) => tape.cm == stored[day]).firstOrNull;
    if (adopted != null) _adopted[day] = adopted;
  }

  /// Leer weicht immer, ein Health-Wert nur einer nicht älteren Messung, eine
  /// Eingabe nie.
  bool _yields(String day, List<OracleTape> tapes, int hour) {
    final current = stored[day];
    if (current == null) return true;
    final source = [
      ...tapes,
      ?_adopted[day],
    ].where((tape) => tape.cm == current).firstOrNull;
    return source != null && hour >= source.hour;
  }
}
