/// Ein Stand der Apple Watch (#831): kumulative Summen aktiver Energie und
/// Distanz seit Beginn der Einheit auf der Uhr. Ein Wert fehlt, wenn die Uhr
/// ihn nicht misst.
class WatchMetricsReading {
  const WatchMetricsReading({
    required this.sessionId,
    required this.atUtc,
    this.activeEnergyKcal,
    this.distanceMeters,
  });

  /// Einheit (Cardio oder Training), zu der der Stand gehört.
  final String sessionId;
  final DateTime atUtc;
  final double? activeEnergyKcal;
  final double? distanceMeters;
}

/// Anteil aktiver Zeit im Zeitraum von [fromUtc] bis [toUtc], zwischen 0 und 1.
typedef WatchActiveShare = double Function(DateTime fromUtc, DateTime toUtc);

/// Gezählte Energie und Distanz der Uhr für eine Einheit (Spec `cardio`,
/// „Zählregel für Uhrwerte“). Zählt Zuwächse der kumulativen Summen mit dem
/// Anteil aktiver Zeit seit dem vorigen Stand; eine fallende Summe beginnt
/// einen neuen Abschnitt (neue Sitzung der Uhr). Der letzte Stand bleibt
/// gespeichert, damit ein App-Neustart weiterzählen kann.
class WatchMetrics {
  const WatchMetrics({
    required this.sinceUtc,
    this.energyKcal,
    this.distanceMeters,
    this.lastEnergySum,
    this.lastDistanceSum,
  });

  /// Noch ohne Stand: der erste Zuwachs zählt ab [startedAtUtc], dem Beginn
  /// der Einheit. Ein fortgesetztes Training beginnt bei [energyKcal].
  const WatchMetrics.start(DateTime startedAtUtc, {double? energyKcal})
    : this(sinceUtc: startedAtUtc, energyKcal: energyKcal);

  /// Null bei unvollständigem oder fremdem JSON.
  static WatchMetrics? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final since = DateTime.tryParse(json['sinceUtc'] as String? ?? '');
    if (since == null) return null;
    return WatchMetrics(
      sinceUtc: since.toUtc(),
      energyKcal: _number(json['energyKcal']),
      distanceMeters: _number(json['distanceMeters']),
      lastEnergySum: _number(json['lastEnergySum']),
      lastDistanceSum: _number(json['lastDistanceSum']),
    );
  }

  /// Zeitpunkt des letzten Stands bzw. Beginn der Einheit.
  final DateTime sinceUtc;

  /// Gezählte Energie in kcal; null, solange die Uhr keine geliefert hat.
  final double? energyKcal;

  /// Gezählte Distanz in Metern; null, solange die Uhr keine geliefert hat.
  final double? distanceMeters;

  /// Summen des letzten Stands der Uhr.
  final double? lastEnergySum;
  final double? lastDistanceSum;

  /// Ob schon ein Stand der Uhr gezählt oder als Ausgangsstand übernommen ist.
  bool get hasReading => lastEnergySum != null || lastDistanceSum != null;

  /// Energie auf ganze kcal für das Speichern; null ohne Uhrenergie.
  double? get roundedEnergyKcal => energyKcal?.roundToDouble();

  /// Distanz auf den Meter in km für das Speichern; null ohne Uhrdistanz oder
  /// bei gerundet 0 m.
  double? get distanceKm {
    final meters = distanceMeters?.round();
    if (meters == null || meters <= 0) return null;
    return meters / 1000;
  }

  /// Zählt [reading]. Ein Stand, der nicht neuer als der vorige ist, ändert
  /// nichts. [activeShare] liefert den Anteil aktiver Zeit seit [sinceUtc].
  WatchMetrics count(
    WatchMetricsReading reading, {
    required WatchActiveShare activeShare,
  }) {
    if (hasReading && !reading.atUtc.isAfter(sinceUtc)) return this;
    final share = activeShare(sinceUtc, reading.atUtc).clamp(0.0, 1.0);
    return WatchMetrics(
      sinceUtc: reading.atUtc.isAfter(sinceUtc) ? reading.atUtc : sinceUtc,
      energyKcal: _add(
        energyKcal,
        lastEnergySum,
        reading.activeEnergyKcal,
        share,
      ),
      distanceMeters: _add(
        distanceMeters,
        lastDistanceSum,
        reading.distanceMeters,
        share,
      ),
      lastEnergySum: reading.activeEnergyKcal ?? lastEnergySum,
      lastDistanceSum: reading.distanceMeters ?? lastDistanceSum,
    );
  }

  /// Übernimmt [reading] nur als Ausgangsstand, ohne ihn zu zählen: Er
  /// gehört zu einem früheren Abschnitt, etwa vor dem Fortsetzen eines
  /// beendeten Trainings. Der nächste Stand zählt seinen Zuwachs dazu; ein
  /// neuerer früherer Stand ersetzt ihn. Ein Stand, der nicht neuer als der
  /// vorige ist, ändert nichts.
  WatchMetrics baseline(WatchMetricsReading reading) {
    if (hasReading && !reading.atUtc.isAfter(sinceUtc)) return this;
    return WatchMetrics(
      sinceUtc: reading.atUtc,
      energyKcal: energyKcal,
      distanceMeters: distanceMeters,
      lastEnergySum: reading.activeEnergyKcal ?? lastEnergySum,
      lastDistanceSum: reading.distanceMeters ?? lastDistanceSum,
    );
  }

  Map<String, Object?> toJson() => {
    'sinceUtc': sinceUtc.toUtc().toIso8601String(),
    if (energyKcal != null) 'energyKcal': energyKcal,
    if (distanceMeters != null) 'distanceMeters': distanceMeters,
    if (lastEnergySum != null) 'lastEnergySum': lastEnergySum,
    if (lastDistanceSum != null) 'lastDistanceSum': lastDistanceSum,
  };

  /// Zuwachs gegenüber [lastSum]; ohne vorige Summe oder bei fallender Summe
  /// zählt die neue Summe selbst.
  static double? _add(
    double? counted,
    double? lastSum,
    double? sum,
    double share,
  ) {
    if (sum == null) return counted;
    final delta = lastSum == null || sum < lastSum ? sum : sum - lastSum;
    return (counted ?? 0) + delta * share;
  }

  static double? _number(Object? value) {
    if (value is! num) return null;
    final number = value.toDouble();
    return number.isFinite && number >= 0 ? number : null;
  }

  @override
  bool operator ==(Object other) =>
      other is WatchMetrics &&
      other.sinceUtc == sinceUtc &&
      other.energyKcal == energyKcal &&
      other.distanceMeters == distanceMeters &&
      other.lastEnergySum == lastEnergySum &&
      other.lastDistanceSum == lastDistanceSum;

  @override
  int get hashCode => Object.hash(
    sinceUtc,
    energyKcal,
    distanceMeters,
    lastEnergySum,
    lastDistanceSum,
  );
}
