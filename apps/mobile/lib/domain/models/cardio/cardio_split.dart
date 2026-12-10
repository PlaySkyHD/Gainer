/// Abschnitt einer Einheit mit Strecke: ein voller Kilometer oder der Rest.
class CardioSplit {
  const CardioSplit({
    required this.index,
    required this.distanceM,
    required this.activeSeconds,
    this.elevationGainM,
    this.elevationLossM,
    this.averageHeartRateBpm,
  });

  /// Höchstzahl laut Server.
  static const maxSplits = 1000;

  factory CardioSplit.fromJson(Map<String, dynamic> json) => CardioSplit(
    index: (json['index'] as num).toInt(),
    distanceM: (json['distanceM'] as num).toInt(),
    activeSeconds: (json['activeSeconds'] as num).toInt(),
    elevationGainM: (json['elevationGainM'] as num?)?.toInt(),
    elevationLossM: (json['elevationLossM'] as num?)?.toInt(),
    averageHeartRateBpm: (json['averageHeartRateBpm'] as num?)?.toInt(),
  );

  /// Beginnt bei 1.
  final int index;

  /// 1.000 bei vollen Kilometern, sonst der Rest.
  final int distanceM;
  final int activeSeconds;

  /// Null ohne Höhenwerte der Strecke.
  final int? elevationGainM;
  final int? elevationLossM;

  /// Null ohne Pulswert im Abschnitt.
  final int? averageHeartRateBpm;

  Map<String, Object?> toJson() => {
    'index': index,
    'distanceM': distanceM,
    'activeSeconds': activeSeconds,
    'elevationGainM': ?elevationGainM,
    'elevationLossM': ?elevationLossM,
    'averageHeartRateBpm': ?averageHeartRateBpm,
  };

  @override
  bool operator ==(Object other) =>
      other is CardioSplit &&
      other.index == index &&
      other.distanceM == distanceM &&
      other.activeSeconds == activeSeconds &&
      other.elevationGainM == elevationGainM &&
      other.elevationLossM == elevationLossM &&
      other.averageHeartRateBpm == averageHeartRateBpm;

  @override
  int get hashCode => Object.hash(
    index,
    distanceM,
    activeSeconds,
    elevationGainM,
    elevationLossM,
    averageHeartRateBpm,
  );

  @override
  String toString() =>
      'CardioSplit($index, $distanceM m, $activeSeconds s, '
      '+$elevationGainM/-$elevationLossM m, $averageHeartRateBpm bpm)';
}

/// Schnellstes zusammenhängendes Stück einer festen Distanz in einer Einheit.
class CardioBestEffort {
  const CardioBestEffort({
    required this.distanceM,
    required this.seconds,
    required this.startOffsetSeconds,
  });

  factory CardioBestEffort.fromJson(Map<String, dynamic> json) =>
      CardioBestEffort(
        distanceM: (json['distanceM'] as num).toInt(),
        seconds: (json['seconds'] as num).toInt(),
        startOffsetSeconds: (json['startOffsetSeconds'] as num).toInt(),
      );

  final int distanceM;

  /// Aktive Zeit für das Stück.
  final int seconds;

  /// Aktive Zeit seit Start, an der das Stück beginnt.
  final int startOffsetSeconds;

  /// Neue Bestzeit: schneller als jede Bestzeit derselben Distanz in
  /// [earlier] (früher gestartete Einheiten derselben Sportart). Ohne
  /// frühere Bestzeit gilt sie als neu; gleich schnell ist keine neue.
  bool isPersonalBest(Iterable<CardioBestEffort> earlier) => earlier
      .where((effort) => effort.distanceM == distanceM)
      .every((effort) => seconds < effort.seconds);

  Map<String, Object?> toJson() => {
    'distanceM': distanceM,
    'seconds': seconds,
    'startOffsetSeconds': startOffsetSeconds,
  };

  @override
  bool operator ==(Object other) =>
      other is CardioBestEffort &&
      other.distanceM == distanceM &&
      other.seconds == seconds &&
      other.startOffsetSeconds == startOffsetSeconds;

  @override
  int get hashCode => Object.hash(distanceM, seconds, startOffsetSeconds);

  @override
  String toString() =>
      'CardioBestEffort($distanceM m, $seconds s ab $startOffsetSeconds s)';
}

/// Aus der Strecke berechnete Werte einer Einheit mit `trackRecorded`
/// (#823): Höhe, Splits und Bestzeiten. Nach dem ersten Speichern
/// unveränderlich; eine Einheit ohne Strecke hat keine.
class CardioTrackStats {
  CardioTrackStats({
    this.elevationGainM,
    this.elevationLossM,
    List<CardioSplit> splits = const [],
    List<CardioBestEffort> bestEfforts = const [],
  }) : splits = List.unmodifiable(splits),
       bestEfforts = List.unmodifiable(bestEfforts);

  /// Aus den Feldern einer Einheit im Sync-Format (camelCase).
  factory CardioTrackStats.fromJson(Map<String, dynamic> json) =>
      CardioTrackStats(
        elevationGainM: (json['elevationGainM'] as num?)?.toInt(),
        elevationLossM: (json['elevationLossM'] as num?)?.toInt(),
        splits: [
          for (final split in (json['splits'] as List?) ?? const [])
            CardioSplit.fromJson(split as Map<String, dynamic>),
        ],
        bestEfforts: [
          for (final effort in (json['bestEfforts'] as List?) ?? const [])
            CardioBestEffort.fromJson(effort as Map<String, dynamic>),
        ],
      );

  /// Null ohne Höhenwerte der Strecke.
  final int? elevationGainM;
  final int? elevationLossM;
  final List<CardioSplit> splits;
  final List<CardioBestEffort> bestEfforts;

  /// Felder der Einheit im Sync-Format; leere Listen und fehlende Höhe
  /// entfallen.
  Map<String, Object?> toJson() => {
    'elevationGainM': ?elevationGainM,
    'elevationLossM': ?elevationLossM,
    if (splits.isNotEmpty) 'splits': [for (final s in splits) s.toJson()],
    if (bestEfforts.isNotEmpty)
      'bestEfforts': [for (final e in bestEfforts) e.toJson()],
  };

  @override
  bool operator ==(Object other) =>
      other is CardioTrackStats &&
      other.elevationGainM == elevationGainM &&
      other.elevationLossM == elevationLossM &&
      _listEquals(other.splits, splits) &&
      _listEquals(other.bestEfforts, bestEfforts);

  @override
  int get hashCode => Object.hash(
    elevationGainM,
    elevationLossM,
    Object.hashAll(splits),
    Object.hashAll(bestEfforts),
  );
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
