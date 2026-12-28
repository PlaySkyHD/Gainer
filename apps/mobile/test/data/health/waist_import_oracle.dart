/// Eine fremde Messung im Modell. Jeder Wert kommt nur einmal vor und steht
/// damit für seine Messung.
typedef OracleTape = ({String id, double cm, int hour});

/// Unabhängiges Soll zur Entscheidungstabelle aus #1217: merkt sich Messungen
/// statt Ledger-Feldern und kennt den Code der Übernahme nicht.
class WaistImportOracle {
  final stored = <String, double?>{};
  final _seen = <String>{};
  final _adopted = <String, OracleTape>{};

  /// Ein Lauf über die sichtbaren Messungen je Tag in Reihenfolge der Ankunft.
  void run(Map<String, List<OracleTape>> visible) {
    visible.forEach(_runDay);
    for (final tapes in visible.values) {
      _seen.addAll(tapes.map((tape) => tape.id));
    }
  }

  void _runDay(String day, List<OracleTape> tapes) {
    // Bei gleicher Stunde zählt die zuletzt angekommene als jüngste.
    final latest = tapes.reduce((a, b) => b.hour >= a.hour ? b : a);
    if (!_seen.contains(latest.id) && _yields(day, tapes, latest)) {
      stored[day] = latest.cm;
    }
    if (stored[day] == latest.cm) _adopted[day] = latest;
  }

  /// Leer weicht immer, ein Health-Wert nur einer nicht älteren Messung, eine
  /// Eingabe nie.
  bool _yields(String day, List<OracleTape> tapes, OracleTape latest) {
    final current = stored[day];
    if (current == null) return true;
    final source = [
      ...tapes,
      ?_adopted[day],
    ].where((tape) => tape.cm == current).firstOrNull;
    return source != null && latest.hour >= source.hour;
  }
}
