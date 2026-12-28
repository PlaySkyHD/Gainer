/// Fremde Taillenmessungen eines lokalen Tages aus Apple Health: die jüngste
/// sowie Kennungen und Werte aller, auf 0,1 cm gerundet und in den Grenzen von
/// `BodyMeasure.waist`.
typedef HealthWaistCandidate = ({
  String localDate,
  String latestId,
  double latestCm,
  Set<String> probeIds,
  Set<double> valuesOfDay,
});

/// Bekannte Messungen eines Tages und die zuletzt übernommene Taille.
typedef WaistLedgerDay = ({Set<String> probeIds, double? importedCm});

const _probeIdsField = 'probeIds';
const _importedCmField = 'waistCm';

/// Was die Übernahme der Taille je Tag schon kennt. Unveränderlich; jede
/// Änderung liefert ein neues Ledger.
class WaistImportLedger {
  const WaistImportLedger._(this._days);

  /// Liest das gespeicherte Ledger; unlesbare Einträge gelten als unbekannt.
  factory WaistImportLedger.parse(Object? raw) => WaistImportLedger._({
    if (raw is Map)
      for (final MapEntry(key: localDate, value: day) in raw.entries)
        if (localDate is String) localDate: ?_parseDay(day),
  });

  final Map<String, WaistLedgerDay> _days;

  static WaistLedgerDay? _parseDay(Object? raw) {
    if (raw is! Map) return null;
    final probeIds = raw[_probeIdsField];
    if (probeIds is! List) return null;
    final importedCm = raw[_importedCmField];
    return (
      probeIds: probeIds.whereType<String>().toSet(),
      importedCm: importedCm is num ? importedCm.toDouble() : null,
    );
  }

  Map<String, Object?> toJson() => {
    for (final MapEntry(key: localDate, value: day) in _days.entries)
      localDate: {
        _probeIdsField: day.probeIds.toList(),
        _importedCmField: day.importedCm,
      },
  };

  /// Ob [day] die gespeicherte Taille [storedCm] ersetzt: nur mit einer neuen
  /// jüngsten Messung und nur einen leeren Wert oder einen, der selbst aus
  /// Apple Health stammt.
  bool takesOver(HealthWaistCandidate day, double? storedCm) {
    final known = _days[day.localDate];
    if (known?.probeIds.contains(day.latestId) ?? false) return false;
    if (storedCm == null) return true;
    if (storedCm == day.latestCm) return false;
    return day.valuesOfDay.contains(storedCm) || known?.importedCm == storedCm;
  }

  /// Vermerkt alle Messungen von [day] bei gespeicherter Taille [storedCm];
  /// dasselbe Ledger, wenn nichts Neues dazukommt. Auch bei behaltener Eingabe
  /// gelten sie als bekannt: Löscht der Nutzer sie, soll keine davon an ihre
  /// Stelle treten.
  WaistImportLedger noted(HealthWaistCandidate day, double? storedCm) {
    final known = _days[day.localDate];
    final next = (
      probeIds: {...?known?.probeIds, ...day.probeIds},
      importedCm: storedCm == day.latestCm ? storedCm : known?.importedCm,
    );
    if (known != null &&
        next.importedCm == known.importedCm &&
        next.probeIds.length == known.probeIds.length) {
      return this;
    }
    return WaistImportLedger._({..._days, day.localDate: next});
  }
}
