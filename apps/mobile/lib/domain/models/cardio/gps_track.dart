import 'dart:math' as math;

import 'cardio_session.dart';

/// Mittlerer Erdradius (IUGG) in Metern für Distanz und Projektion.
const double gpsEarthRadiusMeters = 6371008.8;

/// Ein gespeicherter Ort der Strecke.
class GpsTrackPoint {
  const GpsTrackPoint({
    required this.offsetMs,
    required this.latitudeE6,
    required this.longitudeE6,
    this.altitudeDm,
  });

  /// Millisekunden ab Start der Einheit (Uhrzeit, Pausen eingeschlossen).
  final int offsetMs;

  /// Grad · 10⁶, gerundet.
  final int latitudeE6;
  final int longitudeE6;

  /// Höhe in Dezimetern; null, wenn der Ort keine verlässliche Höhe hatte.
  final int? altitudeDm;

  double get latitude => latitudeE6 / 1e6;
  double get longitude => longitudeE6 / 1e6;
  double? get altitudeM => switch (altitudeDm) {
    final value? => value / 10,
    null => null,
  };

  @override
  bool operator ==(Object other) =>
      other is GpsTrackPoint &&
      other.offsetMs == offsetMs &&
      other.latitudeE6 == latitudeE6 &&
      other.longitudeE6 == longitudeE6 &&
      other.altitudeDm == altitudeDm;

  @override
  int get hashCode =>
      Object.hash(offsetMs, latitudeE6, longitudeE6, altitudeDm);

  @override
  String toString() =>
      'GpsTrackPoint($offsetMs ms, $latitudeE6, $longitudeE6, $altitudeDm dm)';
}

/// Strecke einer Einheit: Punkte in zeitlicher Reihenfolge, wie Recorder,
/// lokale Tabelle und Server sie spaltenweise speichern.
class GpsTrack {
  GpsTrack(Iterable<GpsTrackPoint> points) : points = List.unmodifiable(points);

  /// Höchstzahl gespeicherter Punkte (App dünnt beim Speichern aus).
  static const maxPoints = 15000;

  /// Höchstzahl der Punkte, die der Server über MCP ausgibt.
  static const mcpMaxPoints = 1000;

  factory GpsTrack.fromColumns({
    required List<int> offsetsMs,
    required List<int> latitudesE6,
    required List<int> longitudesE6,
    List<int?>? altitudesDm,
  }) {
    final length = offsetsMs.length;
    if (latitudesE6.length != length ||
        longitudesE6.length != length ||
        (altitudesDm != null && altitudesDm.length != length)) {
      throw ArgumentError('Spalten der Strecke sind unterschiedlich lang.');
    }
    return GpsTrack([
      for (var i = 0; i < length; i++)
        GpsTrackPoint(
          offsetMs: offsetsMs[i],
          latitudeE6: latitudesE6[i],
          longitudeE6: longitudesE6[i],
          altitudeDm: altitudesDm?[i],
        ),
    ]);
  }

  factory GpsTrack.fromJson(Map<String, dynamic> json) => GpsTrack.fromColumns(
    offsetsMs: _ints(json['offsetsMs']),
    latitudesE6: _ints(json['latitudesE6']),
    longitudesE6: _ints(json['longitudesE6']),
    altitudesDm: switch (json['altitudesDm']) {
      final List<dynamic> values => [
        for (final value in values) (value as num?)?.toInt(),
      ],
      _ => null,
    },
  );

  final List<GpsTrackPoint> points;

  bool get isEmpty => points.isEmpty;
  int get length => points.length;

  /// Mindestens ein Punkt hat eine Höhe.
  bool get hasAltitude => points.any((point) => point.altitudeDm != null);

  /// Neue Strecke mit den Punkten an [indices] (aufsteigend).
  GpsTrack select(Iterable<int> indices) =>
      GpsTrack([for (final index in indices) points[index]]);

  /// Spaltenform des Sync- und Server-Vertrags; `altitudesDm` null ohne jede
  /// Höhe.
  Map<String, Object?> toJson() => {
    'offsetsMs': [for (final point in points) point.offsetMs],
    'latitudesE6': [for (final point in points) point.latitudeE6],
    'longitudesE6': [for (final point in points) point.longitudeE6],
    'altitudesDm': hasAltitude
        ? [for (final point in points) point.altitudeDm]
        : null,
  };

  /// Großkreisabstand (Haversine) zweier Punkte in Metern.
  static double distanceMeters(GpsTrackPoint a, GpsTrackPoint b) {
    final lat1 = _radians(a.latitudeE6);
    final lat2 = _radians(b.latitudeE6);
    final dLat = lat2 - lat1;
    final dLon = _radians(b.longitudeE6) - _radians(a.longitudeE6);
    final sinLat = math.sin(dLat / 2);
    final sinLon = math.sin(dLon / 2);
    final h =
        sinLat * sinLat + math.cos(lat1) * math.cos(lat2) * sinLon * sinLon;
    return 2 * gpsEarthRadiusMeters * math.asin(math.min(1.0, math.sqrt(h)));
  }

  static List<int> _ints(Object? value) => [
    for (final item in value! as List<dynamic>) (item as num).toInt(),
  ];
}

double _radians(int e6) => e6 / 1e6 * math.pi / 180;

/// Gerundet wie im Vertrag: halbe Werte von null weg (C#
/// `MidpointRounding.AwayFromZero`).
int _round(double value) => value.round();

/// Lage jedes Punkts auf der Einheit: Segment, aktive Zeit und Distanz bis
/// dorthin. Wächst live mit [append]; beim Beenden neu aufgebaut.
class GpsTrackTimeline {
  GpsTrackTimeline(GpsTrack track, List<CardioPause> pauses) {
    append(track.points, pauses);
  }

  final _points = <GpsTrackPoint>[];
  final _segmentStarts = <int>[];
  final _activeSeconds = <double>[];
  final _distanceMeters = <double>[];

  /// Hängt neue Punkte an. [pauses] sind alle Pausen der Einheit bis jetzt;
  /// frühere Punkte rechnet die Zeitachse nicht neu.
  void append(Iterable<GpsTrackPoint> points, List<CardioPause> pauses) {
    final sorted = _sortedPauses(pauses);
    for (final point in points) {
      final index = _points.length;
      _points.add(point);
      _activeSeconds.add(_activeSecondsAt(point.offsetMs, sorted));
      final previous = index == 0 ? null : _points[index - 1];
      if (previous == null ||
          _pauseBetween(sorted, previous.offsetMs, point.offsetMs)) {
        _segmentStarts.add(index);
        _distanceMeters.add(index == 0 ? 0 : _distanceMeters[index - 1]);
      } else {
        _distanceMeters.add(
          _distanceMeters[index - 1] + GpsTrack.distanceMeters(previous, point),
        );
      }
    }
  }

  List<GpsTrackPoint> get points => List.unmodifiable(_points);

  /// Punkte ab Index [from]; kopiert nur diesen Rest (Karte live).
  List<GpsTrackPoint> pointsFrom(int from) =>
      List.unmodifiable(_points.sublist(from.clamp(0, _points.length)));
  int get length => _points.length;
  bool get isEmpty => _points.isEmpty;

  /// Index des ersten Punkts jedes Segments (zusammenhängend ohne Pause).
  List<int> get segmentStarts => List.unmodifiable(_segmentStarts);

  /// Aktive Sekunden je Punkt: Offset minus davor liegende Pausen.
  List<double> get activeSeconds => List.unmodifiable(_activeSeconds);

  /// Distanz bis zu jedem Punkt in Metern; zwischen Segmenten kommt nichts
  /// hinzu.
  List<double> get distanceMeters => List.unmodifiable(_distanceMeters);

  double get totalMeters => _distanceMeters.isEmpty ? 0 : _distanceMeters.last;

  /// Gespeicherte Distanz: auf ganze Meter gerundet.
  int get roundedMeters => _round(totalMeters);

  double get lastActiveSeconds =>
      _activeSeconds.isEmpty ? 0 : _activeSeconds.last;

  bool isSegmentStart(int index) => _segmentStarts.contains(index);

  /// Früheste aktive Zeit, zu der die Strecke [meters] erreicht; null, wenn
  /// sie nicht so lang ist.
  double? activeSecondsAtDistance(double meters) {
    final index = _firstIndexReaching(meters);
    if (index == null) return null;
    if (index == 0 || _distanceMeters[index] == meters) {
      return _activeSeconds[index];
    }
    return _interpolateTime(index - 1, meters);
  }

  /// Aktive Zeit am Ende des Kilometers [kilometer] (ab 1); null, solange er
  /// nicht voll ist.
  double? kilometerBoundarySeconds(int kilometer) =>
      activeSecondsAtDistance(kilometer * 1000.0);

  /// Sekunden des vollen Kilometers [kilometer] wie in den Splits: Differenz
  /// der gerundeten Grenzen.
  int? kilometerSeconds(int kilometer) {
    final end = kilometerBoundarySeconds(kilometer);
    if (end == null) return null;
    final start = kilometer == 1
        ? 0.0
        : kilometerBoundarySeconds(kilometer - 1)!;
    return _round(end) - _round(start);
  }

  /// Distanz zur aktiven Zeit [seconds], linear zwischen den Punkten.
  double distanceAtActiveSeconds(double seconds) {
    if (_points.isEmpty || seconds <= _activeSeconds.first) return 0;
    var index = _activeSeconds.length - 1;
    while (index > 0 && _activeSeconds[index] > seconds) {
      index--;
    }
    if (index == _activeSeconds.length - 1 ||
        _activeSeconds[index] == seconds) {
      return _distanceMeters[index];
    }
    final t0 = _activeSeconds[index];
    final t1 = _activeSeconds[index + 1];
    final d0 = _distanceMeters[index];
    final d1 = _distanceMeters[index + 1];
    return d0 + (d1 - d0) * (seconds - t0) / (t1 - t0);
  }

  /// Späteste aktive Zeit, zu der die Strecke noch bei [meters] steht
  /// (Beginn eines Stücks).
  double _latestActiveSecondsAtDistance(double meters, int from) {
    var index = from;
    while (index + 1 < _distanceMeters.length &&
        _distanceMeters[index + 1] <= meters) {
      index++;
    }
    if (_distanceMeters[index] == meters ||
        index + 1 == _distanceMeters.length) {
      return _activeSeconds[index];
    }
    return _interpolateTime(index, meters);
  }

  int? _firstIndexReaching(double meters, [int from = 0]) {
    for (var index = from; index < _distanceMeters.length; index++) {
      if (_distanceMeters[index] >= meters) return index;
    }
    return null;
  }

  /// Zeit bei [meters] zwischen den Punkten [index] und [index] + 1 mit
  /// `distance[index] < meters < distance[index + 1]`.
  double _interpolateTime(int index, double meters) {
    final d0 = _distanceMeters[index];
    final d1 = _distanceMeters[index + 1];
    final t0 = _activeSeconds[index];
    final t1 = _activeSeconds[index + 1];
    return t0 + (t1 - t0) * (meters - d0) / (d1 - d0);
  }

  static List<CardioPause> _sortedPauses(List<CardioPause> pauses) =>
      [...pauses]
        ..sort((a, b) => a.startOffsetSeconds.compareTo(b.startOffsetSeconds));

  /// Aktive Sekunden bei [offsetMs]: eine Pause, in der der Punkt liegt,
  /// zählt bis zum Punkt.
  static double _activeSecondsAt(int offsetMs, List<CardioPause> sorted) {
    var paused = 0;
    for (final pause in sorted) {
      final start = pause.startOffsetSeconds * 1000;
      if (offsetMs <= start) break;
      paused += math.min(offsetMs, pause.endOffsetSeconds * 1000) - start;
    }
    return (offsetMs - paused) / 1000;
  }

  /// Liegt eine Pause ganz oder teilweise zwischen zwei Punkten? Dann zählt
  /// zwischen ihnen keine Distanz, und der zweite beginnt ein Segment.
  static bool _pauseBetween(
    List<CardioPause> sorted,
    int previousMs,
    int currentMs,
  ) => sorted.any(
    (pause) =>
        pause.startOffsetSeconds * 1000 < currentMs &&
        pause.endOffsetSeconds * 1000 > previousMs,
  );
}

/// Geglättete Höhe, Anstieg und Abstieg einer Strecke.
class GpsElevation {
  GpsElevation._(this.smoothedMeters, this._gainAt, this._lossAt);

  /// Schwelle, ab der eine Höhenänderung zählt.
  static const thresholdMeters = 3.0;

  /// Null, wenn kein Punkt eine Höhe hat.
  static GpsElevation? of(GpsTrack track) {
    if (!track.hasAltitude) return null;
    final smoothed = _median(_filled(track.points));
    final gainAt = List<double>.filled(smoothed.length, 0);
    final lossAt = List<double>.filled(smoothed.length, 0);
    var anchor = smoothed.first;
    for (var index = 1; index < smoothed.length; index++) {
      final change = smoothed[index] - anchor;
      if (change >= thresholdMeters) {
        gainAt[index] = change;
      } else if (change <= -thresholdMeters) {
        lossAt[index] = -change;
      } else {
        continue;
      }
      anchor = smoothed[index];
    }
    return GpsElevation._(List.unmodifiable(smoothed), gainAt, lossAt);
  }

  /// Höhe je Punkt in Metern nach Füllen und gleitendem Median über 5 Punkte.
  final List<double> smoothedMeters;
  final List<double> _gainAt;
  final List<double> _lossAt;

  int get gainM => _round(_sum(_gainAt, 0, _gainAt.length));
  int get lossM => _round(_sum(_lossAt, 0, _lossAt.length));

  /// Anstieg und Abstieg, die am Punkt [index] gezählt werden.
  double gainAt(int index) => _gainAt[index];
  double lossAt(int index) => _lossAt[index];

  static double _sum(List<double> values, int from, int to) {
    var sum = 0.0;
    for (var index = from; index < to; index++) {
      sum += values[index];
    }
    return sum;
  }

  /// Fehlende Höhen linear aus den nächsten vorhandenen Nachbarn, an den
  /// Rändern der nächste Wert.
  static List<double> _filled(List<GpsTrackPoint> points) {
    final known = [
      for (var index = 0; index < points.length; index++)
        if (points[index].altitudeDm != null) index,
    ];
    final values = List<double>.filled(points.length, 0);
    var next = 0;
    for (var index = 0; index < points.length; index++) {
      while (next < known.length && known[next] < index) {
        next++;
      }
      values[index] = _filledAt(points, known, next, index);
    }
    return values;
  }

  /// Höhe bei [index]; [next] ist die Position des ersten bekannten Index
  /// ab [index] in [known].
  static double _filledAt(
    List<GpsTrackPoint> points,
    List<int> known,
    int next,
    int index,
  ) {
    if (next == known.length) return points[known.last].altitudeM!;
    final right = known[next];
    if (right == index || next == 0) return points[right].altitudeM!;
    final left = known[next - 1];
    final leftValue = points[left].altitudeM!;
    final rightValue = points[right].altitudeM!;
    return leftValue +
        (rightValue - leftValue) * (index - left) / (right - left);
  }

  /// Gleitender Median über 5 Punkte; am Rand verkürzt, bei gerader Anzahl
  /// das Mittel der beiden mittleren Werte.
  static List<double> _median(List<double> values) => [
    for (var index = 0; index < values.length; index++)
      _medianOf(
        values.sublist(
          math.max(0, index - 2),
          math.min(values.length, index + 3),
        ),
      ),
  ];

  static double _medianOf(List<double> window) {
    final sorted = [...window]..sort();
    final middle = sorted.length ~/ 2;
    return sorted.length.isOdd
        ? sorted[middle]
        : (sorted[middle - 1] + sorted[middle]) / 2;
  }
}

/// Werte einer beendeten Einheit aus ihrer Strecke.
class GpsTrackAnalysis {
  GpsTrackAnalysis._({
    required this.timeline,
    required this.elevation,
    required this.splits,
    required this.bestEfforts,
  });

  /// Rechnet Distanz, Höhe, Splits und Bestzeiten. [heartRateBpm] ist die
  /// Pulsreihe der Einheit (ein Wert je [sampleIntervalSeconds] ab Start,
  /// 0 = kein Signal).
  factory GpsTrackAnalysis.of({
    required GpsTrack track,
    required List<CardioPause> pauses,
    required CardioActivityType activityType,
    List<int> heartRateBpm = const [],
    int sampleIntervalSeconds = CardioSession.defaultSampleIntervalSeconds,
  }) {
    final timeline = GpsTrackTimeline(track, pauses);
    final elevation = GpsElevation.of(track);
    final heartRate = _HeartRateWindow(
      heartRateBpm,
      sampleIntervalSeconds,
      GpsTrackTimeline._sortedPauses(pauses),
    );
    return GpsTrackAnalysis._(
      timeline: timeline,
      elevation: elevation,
      splits: _splits(timeline, elevation, heartRate),
      bestEfforts: [
        for (final distance in bestEffortDistances(activityType))
          ?_bestEffort(timeline, distance),
      ],
    );
  }

  final GpsTrackTimeline timeline;

  /// Null ohne Höhenwerte.
  final GpsElevation? elevation;
  final List<CardioSplit> splits;
  final List<CardioBestEffort> bestEfforts;

  int get distanceMeters => timeline.roundedMeters;

  /// Distanz in km mit drei Nachkommastellen wie gespeichert.
  double get distanceKm => distanceMeters / 1000;
  int? get elevationGainM => elevation?.gainM;
  int? get elevationLossM => elevation?.lossM;

  /// Distanzen der Bestzeiten je Sportart; Gehen und Wandern haben keine.
  static List<int> bestEffortDistances(CardioActivityType type) =>
      switch (type) {
        CardioActivityType.running => const [1000, 5000, 10000, 21097, 42195],
        CardioActivityType.outdoorCycling => const [10000, 20000, 40000],
        _ => const [],
      };

  static List<CardioSplit> _splits(
    GpsTrackTimeline timeline,
    GpsElevation? elevation,
    _HeartRateWindow heartRate,
  ) {
    final total = timeline.roundedMeters;
    if (timeline.isEmpty || total <= 0) return const [];
    final full = total ~/ 1000;
    final count = total % 1000 > 0 ? full + 1 : full;
    if (count > CardioSplit.maxSplits) return const [];
    final bounds = <double>[0];
    for (var kilometer = 1; kilometer < count; kilometer++) {
      bounds.add(
        timeline.kilometerBoundarySeconds(kilometer) ??
            timeline.lastActiveSeconds,
      );
    }
    bounds.add(timeline.lastActiveSeconds);
    final (gains, losses) = _splitElevation(timeline, elevation, count);
    return [
      for (var index = 1; index <= count; index++)
        CardioSplit(
          index: index,
          distanceM: index <= full ? 1000 : total - full * 1000,
          activeSeconds: _round(bounds[index]) - _round(bounds[index - 1]),
          elevationGainM: gains == null ? null : _round(gains[index - 1]),
          elevationLossM: losses == null ? null : _round(losses[index - 1]),
          averageHeartRateBpm: heartRate.average(
            bounds[index - 1],
            bounds[index],
          ),
        ),
    ];
  }

  /// Anstieg und Abstieg je Split: was an einem Punkt gezählt wird, gehört
  /// zu dessen Split. Ein Punkt bis einschließlich `k · 1000 m` gehört zu
  /// Split k (ab 1, höchstens [count]).
  static (List<double>?, List<double>?) _splitElevation(
    GpsTrackTimeline timeline,
    GpsElevation? elevation,
    int count,
  ) {
    if (elevation == null) return (null, null);
    final gains = List<double>.filled(count, 0);
    final losses = List<double>.filled(count, 0);
    final distances = timeline._distanceMeters;
    for (var index = 0; index < distances.length; index++) {
      final split = (distances[index] / 1000).ceil().clamp(1, count) - 1;
      gains[split] += elevation.gainAt(index);
      losses[split] += elevation.lossAt(index);
    }
    return (gains, losses);
  }

  /// Kürzeste aktive Zeit über ein zusammenhängendes Stück von [distance]
  /// Metern; null, wenn die Strecke kürzer ist.
  static CardioBestEffort? _bestEffort(
    GpsTrackTimeline timeline,
    int distance,
  ) {
    final meters = distance.toDouble();
    if (timeline.isEmpty || meters > timeline.totalMeters) return null;
    _Window? best;
    final windows = [
      ..._windowsEndingAtPoints(timeline, meters),
      ..._windowsStartingAtPoints(timeline, meters),
    ];
    for (final window in windows) {
      if (best == null || window.seconds < best.seconds) best = window;
    }
    if (best == null || _round(best.seconds) <= 0) return null;
    return CardioBestEffort(
      distanceM: distance,
      seconds: _round(best.seconds),
      startOffsetSeconds: _round(best.start),
    );
  }

  /// Stücke, die an einem Punkt enden; Beginn interpoliert.
  static Iterable<_Window> _windowsEndingAtPoints(
    GpsTrackTimeline timeline,
    double meters,
  ) sync* {
    final distances = timeline._distanceMeters;
    var from = 0;
    for (var end = 0; end < distances.length; end++) {
      final startMeters = distances[end] - meters;
      if (startMeters < 0) continue;
      while (from + 1 < distances.length &&
          distances[from + 1] <= startMeters) {
        from++;
      }
      final start = timeline._latestActiveSecondsAtDistance(startMeters, from);
      yield _Window(start, timeline._activeSeconds[end] - start);
    }
  }

  /// Stücke, die an einem Punkt beginnen; Ende interpoliert.
  static Iterable<_Window> _windowsStartingAtPoints(
    GpsTrackTimeline timeline,
    double meters,
  ) sync* {
    final distances = timeline._distanceMeters;
    var to = 0;
    for (var start = 0; start < distances.length; start++) {
      final endMeters = distances[start] + meters;
      if (endMeters > timeline.totalMeters) break;
      while (distances[to] < endMeters) {
        to++;
      }
      final startSeconds = timeline._activeSeconds[start];
      final endSeconds = distances[to] == endMeters
          ? timeline._activeSeconds[to]
          : timeline._interpolateTime(to - 1, endMeters);
      yield _Window(startSeconds, endSeconds - startSeconds);
    }
  }
}

class _Window {
  const _Window(this.start, this.seconds);

  final double start;
  final double seconds;
}

/// Pulsreihe mit Pausen: Mittel über die Intervalle zwischen zwei aktiven
/// Zeitpunkten.
class _HeartRateWindow {
  const _HeartRateWindow(this.values, this.intervalSeconds, this.pauses);

  final List<int> values;
  final int intervalSeconds;
  final List<CardioPause> pauses;

  /// Mittel der Werte ≠ 0, deren Intervallbeginn (Uhrzeit) in
  /// `[wall(from), wall(to))` liegt und nicht in einer Pause; null ohne Wert.
  int? average(double fromActive, double toActive) {
    if (values.isEmpty || intervalSeconds <= 0) return null;
    final begin = _wallSeconds(fromActive);
    final end = _wallSeconds(toActive);
    var sum = 0;
    var count = 0;
    for (var k = (begin / intervalSeconds).ceil(); k < values.length; k++) {
      final second = k * intervalSeconds;
      if (second >= end) break;
      if (values[k] == 0 || CardioPause.isPaused(pauses, second)) continue;
      sum += values[k];
      count++;
    }
    return count == 0 ? null : _round(sum / count);
  }

  /// Uhrzeit zur aktiven Zeit: Pausen, die vorher beginnen, verschieben sie.
  double _wallSeconds(double active) {
    var wall = active;
    var pausedBefore = 0;
    for (final pause in pauses) {
      if (active <= pause.startOffsetSeconds - pausedBefore) break;
      wall += pause.durationSeconds;
      pausedBefore += pause.durationSeconds;
    }
    return wall;
  }
}

/// Live-Werte einer laufenden Einheit mit Strecke.
abstract final class GpsLiveTempo {
  /// Strecke, ab der zu Fuß ein Tempo erscheint.
  static const paceWindowMeters = 200.0;

  /// Zeitraum der Geschwindigkeit auf dem Rad.
  static const speedWindowSeconds = 10.0;

  /// Ohne neuen Punkt seit dieser Zeit gilt der Nutzer als stehend.
  static const staleAfterMs = 10000;

  /// Tempo zu Fuß in Sekunden je km aus der aktiven Zeit der letzten 200 m;
  /// null unter 200 m, in der Pause oder ohne Punkt seit mehr als 10 s.
  static double? paceSecondsPerKm(
    GpsTrackTimeline timeline, {
    required int nowOffsetMs,
    required bool paused,
  }) {
    if (!_current(timeline, nowOffsetMs, paused)) return null;
    final total = timeline.totalMeters;
    if (total < paceWindowMeters) return null;
    final start = timeline._latestActiveSecondsAtDistance(
      total - paceWindowMeters,
      0,
    );
    return (timeline.lastActiveSeconds - start) / (paceWindowMeters / 1000);
  }

  /// Geschwindigkeit auf dem Rad in km/h aus Distanz und aktiver Zeit der
  /// letzten 10 s; null vor 10 s Strecke, in der Pause oder ohne Punkt seit
  /// mehr als 10 s.
  static double? speedKmh(
    GpsTrackTimeline timeline, {
    required int nowOffsetMs,
    required bool paused,
  }) {
    if (!_current(timeline, nowOffsetMs, paused)) return null;
    final from = timeline.lastActiveSeconds - speedWindowSeconds;
    if (from < timeline._activeSeconds.first) return null;
    final meters =
        timeline.totalMeters - timeline.distanceAtActiveSeconds(from);
    return meters / speedWindowSeconds * 3.6;
  }

  /// Ø-Tempo zu Fuß in Sekunden je km; null unter 200 m.
  static double? averagePaceSecondsPerKm(double meters, double activeSeconds) =>
      meters < paceWindowMeters ? null : activeSeconds / (meters / 1000);

  /// Ø-Geschwindigkeit in km/h; null ohne aktive Zeit oder Strecke.
  static double? averageSpeedKmh(double meters, double activeSeconds) =>
      meters <= 0 || activeSeconds <= 0 ? null : meters / activeSeconds * 3.6;

  static bool _current(
    GpsTrackTimeline timeline,
    int nowOffsetMs,
    bool paused,
  ) =>
      !paused &&
      !timeline.isEmpty &&
      nowOffsetMs - timeline._points.last.offsetMs <= staleAfterMs;
}

/// Ausdünnen einer Strecke (Ramer-Douglas-Peucker je Segment).
abstract final class GpsTrackThinning {
  /// Indizes der Punkte, die bleiben: alle, solange es höchstens [maxPoints]
  /// sind; sonst Ramer-Douglas-Peucker je Segment mit der kleinsten
  /// Toleranz aus 1 m, 2 m, 3 m …, bei der höchstens [maxPoints] bleiben.
  /// Anfang und Ende jedes Segments bleiben immer.
  static List<int> keptIndices(
    GpsTrack track,
    List<CardioPause> pauses,
    int maxPoints,
  ) {
    final length = track.length;
    if (length <= maxPoints) return [for (var i = 0; i < length; i++) i];
    final timeline = GpsTrackTimeline(track, pauses);
    final ends = <int>{};
    final starts = timeline._segmentStarts;
    for (var segment = 0; segment < starts.length; segment++) {
      ends
        ..add(starts[segment])
        ..add(
          segment + 1 < starts.length ? starts[segment + 1] - 1 : length - 1,
        );
    }
    final importance = _importance(track, starts, length);
    final tolerance = _tolerance(importance, maxPoints - ends.length);
    return [
      for (var index = 0; index < length; index++)
        if (ends.contains(index) || importance[index] > tolerance) index,
    ];
  }

  static GpsTrack thin(
    GpsTrack track,
    List<CardioPause> pauses,
    int maxPoints,
  ) => track.length <= maxPoints
      ? track
      : track.select(keptIndices(track, pauses, maxPoints));

  /// Toleranz, bis zu der ein Punkt bleibt: sein Abstand im RDP-Baum,
  /// höchstens der seiner Vorgänger (ein Punkt bleibt nur, wenn alle
  /// Teilungen darüber bleiben). Segmentgrenzen und nie geteilte Punkte 0.
  static List<double> _importance(
    GpsTrack track,
    List<int> starts,
    int length,
  ) {
    final projected = _project(track.points);
    final importance = List<double>.filled(length, 0);
    final stack = <(int, int, double)>[];
    for (var segment = 0; segment < starts.length; segment++) {
      final end = segment + 1 < starts.length
          ? starts[segment + 1] - 1
          : length - 1;
      stack.add((starts[segment], end, double.infinity));
    }
    while (stack.isNotEmpty) {
      final (from, to, limit) = stack.removeLast();
      if (to - from < 2) continue;
      final (index, distance) = _farthest(projected, from, to);
      if (distance <= 0) continue;
      final value = math.min(distance, limit);
      importance[index] = value;
      stack
        ..add((from, index, value))
        ..add((index, to, value));
    }
    return importance;
  }

  /// Kleinste ganze Toleranz ≥ 1 m, bei der höchstens [room] Punkte außer
  /// den Segmentgrenzen bleiben.
  static double _tolerance(List<double> importance, int room) {
    final values = importance.where((value) => value > 1).toList()
      ..sort((a, b) => b.compareTo(a));
    if (values.length <= math.max(0, room)) return 1;
    if (room <= 0) return double.infinity;
    return math.max(1, values[room].ceilToDouble());
  }

  /// Punkt mit dem größten Abstand zur Strecke zwischen [from] und [to]
  /// (erster bei Gleichstand).
  static (int, double) _farthest(
    List<(double, double)> points,
    int from,
    int to,
  ) {
    var best = from + 1;
    var bestDistance = -1.0;
    for (var index = from + 1; index < to; index++) {
      final distance = _segmentDistance(
        points[index],
        points[from],
        points[to],
      );
      if (distance > bestDistance) {
        best = index;
        bestDistance = distance;
      }
    }
    return (best, bestDistance);
  }

  /// Abstand von [p] zur Strecke [a]–[b] in Metern.
  static double _segmentDistance(
    (double, double) p,
    (double, double) a,
    (double, double) b,
  ) {
    final (px, py) = p;
    final (ax, ay) = a;
    final (bx, by) = b;
    final dx = bx - ax;
    final dy = by - ay;
    final lengthSquared = dx * dx + dy * dy;
    var t = 0.0;
    if (lengthSquared > 0) {
      t = ((px - ax) * dx + (py - ay) * dy) / lengthSquared;
      t = math.min(1.0, math.max(0.0, t));
    }
    final qx = ax + t * dx;
    final qy = ay + t * dy;
    return math.sqrt((px - qx) * (px - qx) + (py - qy) * (py - qy));
  }

  /// Lokale äquidistante Projektion um den ersten Punkt in Metern.
  static List<(double, double)> _project(List<GpsTrackPoint> points) {
    final originLat = _radians(points.first.latitudeE6);
    final originLon = _radians(points.first.longitudeE6);
    final scale = math.cos(originLat) * gpsEarthRadiusMeters;
    return [
      for (final point in points)
        (
          (_radians(point.longitudeE6) - originLon) * scale,
          (_radians(point.latitudeE6) - originLat) * gpsEarthRadiusMeters,
        ),
    ];
  }
}

/// Grobe Form der Strecke für MCP, ohne Koordinaten.
class GpsRouteSummary {
  const GpsRouteSummary({
    required this.pointCount,
    required this.isLoop,
    required this.startToFinishMeters,
    required this.maxDistanceFromStartMeters,
  });

  /// Start und Ziel liegen näher als das beieinander.
  static const loopMeters = 200.0;

  /// Null ohne Punkt.
  static GpsRouteSummary? of(GpsTrack track) {
    if (track.isEmpty) return null;
    final first = track.points.first;
    var maxDistance = 0.0;
    for (final point in track.points) {
      maxDistance = math.max(
        maxDistance,
        GpsTrack.distanceMeters(first, point),
      );
    }
    final startToFinish = GpsTrack.distanceMeters(first, track.points.last);
    return GpsRouteSummary(
      pointCount: track.length,
      isLoop: startToFinish < loopMeters,
      startToFinishMeters: _round(startToFinish),
      maxDistanceFromStartMeters: _round(maxDistance),
    );
  }

  final int pointCount;
  final bool isLoop;
  final int startToFinishMeters;
  final int maxDistanceFromStartMeters;

  Map<String, Object?> toJson() => {
    'pointCount': pointCount,
    'isLoop': isLoop,
    'startToFinishMeters': startToFinishMeters,
    'maxDistanceFromStartMeters': maxDistanceFromStartMeters,
  };
}
