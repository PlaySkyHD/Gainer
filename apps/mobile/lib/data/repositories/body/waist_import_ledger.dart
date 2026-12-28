/// Fremde Taillenmessungen eines lokalen Tages aus Apple Health: die jüngsten,
/// alle vom selben Zeitpunkt und nach Kennung sortiert, sowie Kennungen und
/// Werte aller, auf 0,1 cm gerundet und in den Grenzen von
/// `BodyMeasure.waist`.
typedef HealthWaistCandidate = ({
  String localDate,
  List<({String id, double cm})> latest,
  DateTime latestAtUtc,
  Set<String> probeIds,
  Set<double> valuesOfDay,
});

/// Bekannte Messungen eines Tages, die zuletzt übernommene Taille und wann sie
/// gemessen wurde.
typedef WaistLedgerDay = ({
  Set<String> probeIds,
  double? importedCm,
  DateTime? importedAtUtc,
});

const _probeIdsField = 'probeIds';
const _importedCmField = 'waistCm';
const _importedAtField = 'measuredAtUtcMs';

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
    final importedAt = raw[_importedAtField];
    return (
      probeIds: probeIds.whereType<String>().toSet(),
      importedCm: importedCm is num ? importedCm.toDouble() : null,
      importedAtUtc: importedAt is int
          ? DateTime.fromMillisecondsSinceEpoch(importedAt, isUtc: true)
          : null,
    );
  }

  Map<String, Object?> toJson() => {
    for (final MapEntry(key: localDate, value: day) in _days.entries)
      localDate: {
        _probeIdsField: day.probeIds.toList(),
        _importedCmField: day.importedCm,
        _importedAtField: day.importedAtUtc?.millisecondsSinceEpoch,
      },
  };

  /// Taille, mit der [day] die gespeicherte [storedCm] ersetzt, sonst null. Es
  /// braucht eine neue jüngste Messung, und nur ein leerer Wert oder einer, der
  /// selbst aus Apple Health stammt, weicht ihr. Steht eine bekannte Messung mit
  /// demselben Zeitpunkt daneben, zählt die neue. Eine übernommene Taille weicht keiner älteren
  /// Messung, die erst später in Apple Health ankam; eine neue mit demselben
  /// Messzeitpunkt ersetzt sie, etwa nach einer Korrektur in der Quelle.
  double? replacementFor(HealthWaistCandidate day, double? storedCm) {
    final fresh = [
      for (final (:id, :cm) in day.latest)
        if (!_knows(id)) cm,
    ];
    if (fresh.isEmpty || fresh.contains(storedCm)) return null;
    return storedCm == null || _yields(day, storedCm) ? fresh.last : null;
  }

  bool _yields(HealthWaistCandidate day, double storedCm) {
    final known = _days[day.localDate];
    if (known?.importedCm != storedCm) {
      return day.valuesOfDay.contains(storedCm);
    }
    final importedAt = known?.importedAtUtc;
    return importedAt == null || !day.latestAtUtc.isBefore(importedAt);
  }

  /// Sucht über alle Tage: Nach einem Zeitzonenwechsel kann dieselbe Messung
  /// auf den Nachbartag fallen.
  bool _knows(String probeId) =>
      _days.values.any((day) => day.probeIds.contains(probeId));

  /// Vermerkt alle Messungen von [day] bei gespeicherter Taille [storedCm];
  /// dasselbe Ledger, wenn nichts Neues dazukommt. Auch bei behaltener Eingabe
  /// gelten sie als bekannt: Löscht der Nutzer sie, soll keine davon an ihre
  /// Stelle treten.
  WaistImportLedger noted(HealthWaistCandidate day, double? storedCm) {
    final known = _days[day.localDate];
    final imported = day.latest.any((probe) => probe.cm == storedCm);
    final next = (
      probeIds: {...?known?.probeIds, ...day.probeIds},
      importedCm: imported ? storedCm : known?.importedCm,
      importedAtUtc: imported
          ? _later(day.latestAtUtc, known, storedCm)
          : known?.importedAtUtc,
    );
    if (known != null &&
        next.importedCm == known.importedCm &&
        next.importedAtUtc == known.importedAtUtc &&
        next.probeIds.length == known.probeIds.length) {
      return this;
    }
    return WaistImportLedger._({..._days, day.localDate: next});
  }

  /// Messzeitpunkt der übernommenen Taille; eine ältere Messung mit demselben
  /// Wert macht sie nicht älter.
  static DateTime _later(
    DateTime latest,
    WaistLedgerDay? known,
    double? storedCm,
  ) {
    final earlier = known?.importedCm == storedCm ? known?.importedAtUtc : null;
    return earlier != null && earlier.isAfter(latest) ? earlier : latest;
  }
}
