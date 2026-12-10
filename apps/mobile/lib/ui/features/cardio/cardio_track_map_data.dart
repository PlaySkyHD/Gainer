import 'dart:math' as math;

import '../../../domain/models/cardio/cardio_pause.dart';
import '../../../domain/models/cardio/gps_track.dart';

/// Marke auf der Streckenkarte: Kilometer („1“), „Start“ oder „Ziel“.
class GainerTrackMapMarker {
  const GainerTrackMapMarker({
    required this.latitudeE6,
    required this.longitudeE6,
    required this.label,
  });

  static const startLabel = 'Start';
  static const finishLabel = 'Ziel';

  final int latitudeE6;
  final int longitudeE6;
  final String label;

  bool get isStart => label == startLabel;
  bool get isFinish => label == finishLabel;

  /// Format der Plattformansicht `gainer/track-map`.
  Map<String, Object> toPlatform() => {
    'latitudeE6': latitudeE6,
    'longitudeE6': longitudeE6,
    'label': label,
  };

  @override
  bool operator ==(Object other) =>
      other is GainerTrackMapMarker &&
      other.latitudeE6 == latitudeE6 &&
      other.longitudeE6 == longitudeE6 &&
      other.label == label;

  @override
  int get hashCode => Object.hash(latitudeE6, longitudeE6, label);

  @override
  String toString() =>
      'GainerTrackMapMarker($label, $latitudeE6, $longitudeE6)';
}

/// Was die Detailkarte einer gespeicherten Strecke zeigt (#823): Punkte mit
/// Segmenten, je Punkt die Lage des Tempos zwischen dem langsamsten und
/// dem schnellsten Zehntel (0 bis 1), Start, Ziel und Kilometermarken.
class CardioTrackMapData {
  CardioTrackMapData._({
    required this.points,
    required this.segmentStarts,
    required this.distanceMeters,
    required this.tempo,
    required this.markers,
  });

  /// Rechnet die Karte aus der gespeicherten Strecke und den Pausen der
  /// Einheit (sie trennen die Segmente wie in der Auswertung).
  factory CardioTrackMapData.of(GpsTrack track, List<CardioPause> pauses) {
    final timeline = GpsTrackTimeline(track, pauses);
    return CardioTrackMapData._(
      points: timeline.points,
      segmentStarts: timeline.segmentStarts,
      distanceMeters: timeline.distanceMeters,
      tempo: tempoFractions(timeline),
      markers: markersOf(timeline),
    );
  }

  final List<GpsTrackPoint> points;
  final List<int> segmentStarts;

  /// Distanz bis zu jedem Punkt ohne Pausen (x-Achse des Höhenprofils).
  final List<double> distanceMeters;

  /// Je Punkt 0 (langsamstes Zehntel oder langsamer) bis 1 (schnellstes
  /// Zehntel oder schneller).
  final List<double> tempo;
  final List<GainerTrackMapMarker> markers;

  /// Punkte je Seite, über die das Tempo eines Punkts gemittelt wird; GPS
  /// schwankt von Punkt zu Punkt.
  static const smoothing = 2;

  /// Liegen langsamstes und schnellstes Zehntel enger beisammen (m/s), gilt
  /// die Strecke als gleich schnell: Rundung und Rauschen färben sonst eine
  /// gleichmäßige Einheit von einem Ende der Skala zum anderen.
  static const minSpreadMetersPerSecond = 0.1;

  /// Höchstens so viele Kilometermarken; darüber gilt jede 2., 5., 10. …
  static const maxKilometerMarkers = 20;

  /// Lage jedes Punkts zwischen dem langsamsten Zehntel (0) und dem
  /// schnellsten (1). Tempo eines Punkts: Geschwindigkeit vom Vorgänger im
  /// selben Segment (der erste Punkt eines Segments nimmt die zum
  /// Nachfolger), gemittelt über [smoothing] Nachbarn je Seite im Segment.
  /// Gleich schnelle Strecken liegen in der Mitte (0,5), auch wenn sie nur
  /// um weniger als [minSpreadMetersPerSecond] schwanken.
  static List<double> tempoFractions(GpsTrackTimeline timeline) {
    final count = timeline.length;
    if (count == 0) return const [];
    final raw = _rawSpeeds(timeline);
    final smoothed = _smoothed(raw, _segmentIds(timeline));
    final known = [for (final speed in smoothed) ?speed]..sort();
    if (known.isEmpty) return List.filled(count, 0.5);
    final slow = _quantile(known, 0.1);
    final fast = _quantile(known, 0.9);
    return [
      for (final speed in smoothed)
        if (speed == null || fast - slow < minSpreadMetersPerSecond)
          0.5
        else
          ((speed - slow) / (fast - slow)).clamp(0.0, 1.0),
    ];
  }

  /// Start, Ziel und volle Kilometer auf der Linie (linear zwischen den
  /// beiden Punkten, zwischen denen die Distanz den Kilometer erreicht).
  static List<GainerTrackMapMarker> markersOf(GpsTrackTimeline timeline) {
    if (timeline.isEmpty) return const [];
    final points = timeline.points;
    final distances = timeline.distanceMeters;
    final kilometers = timeline.totalMeters ~/ 1000;
    final step = kilometerStep(kilometers);
    final markers = <GainerTrackMapMarker>[
      _markerAt(points.first, GainerTrackMapMarker.startLabel),
    ];
    var index = 1;
    for (var km = step; km <= kilometers; km += step) {
      final meters = km * 1000.0;
      while (index < distances.length && distances[index] < meters) {
        index++;
      }
      if (index >= distances.length) break;
      final before = distances[index - 1];
      final share = distances[index] == before
          ? 1.0
          : (meters - before) / (distances[index] - before);
      markers.add(_between(points[index - 1], points[index], share, '$km'));
    }
    if (points.length > 1) {
      markers.add(_markerAt(points.last, GainerTrackMapMarker.finishLabel));
    }
    return List.unmodifiable(markers);
  }

  /// Abstand der Kilometermarken: 1, 2, 5, 10, 20, 50 … km, sodass höchstens
  /// [maxKilometerMarkers] Marken entstehen.
  static int kilometerStep(int kilometers) {
    var step = 1;
    for (var magnitude = 1; ; magnitude *= 10) {
      for (final factor in const [1, 2, 5]) {
        step = factor * magnitude;
        if (kilometers ~/ step <= maxKilometerMarkers) return step;
      }
    }
  }

  static GainerTrackMapMarker _markerAt(GpsTrackPoint point, String label) =>
      GainerTrackMapMarker(
        latitudeE6: point.latitudeE6,
        longitudeE6: point.longitudeE6,
        label: label,
      );

  static GainerTrackMapMarker _between(
    GpsTrackPoint a,
    GpsTrackPoint b,
    double share,
    String label,
  ) => GainerTrackMapMarker(
    latitudeE6: (a.latitudeE6 + (b.latitudeE6 - a.latitudeE6) * share).round(),
    longitudeE6: (a.longitudeE6 + (b.longitudeE6 - a.longitudeE6) * share)
        .round(),
    label: label,
  );

  /// Geschwindigkeit (m/s aktiver Zeit) vom Vorgänger im selben Segment;
  /// null am Segmentanfang ohne Nachfolger und ohne messbare Zeit.
  static List<double?> _rawSpeeds(GpsTrackTimeline timeline) {
    final count = timeline.length;
    final seconds = timeline.activeSeconds;
    final meters = timeline.distanceMeters;
    final starts = timeline.segmentStarts.toSet();
    double? between(int from, int to) {
      final time = seconds[to] - seconds[from];
      return time > 0 ? (meters[to] - meters[from]) / time : null;
    }

    return [
      for (var i = 0; i < count; i++)
        if (!starts.contains(i))
          between(i - 1, i)
        else if (i + 1 < count && !starts.contains(i + 1))
          between(i, i + 1)
        else
          null,
    ];
  }

  static List<int> _segmentIds(GpsTrackTimeline timeline) {
    final starts = timeline.segmentStarts.toSet();
    var segment = -1;
    return [
      for (var i = 0; i < timeline.length; i++)
        starts.contains(i) ? ++segment : segment,
    ];
  }

  static List<double?> _smoothed(List<double?> raw, List<int> segments) => [
    for (var i = 0; i < raw.length; i++) _meanAround(raw, segments, i),
  ];

  static double? _meanAround(List<double?> raw, List<int> segments, int i) {
    var sum = 0.0;
    var count = 0;
    final from = math.max(0, i - smoothing);
    final to = math.min(raw.length - 1, i + smoothing);
    for (var j = from; j <= to; j++) {
      final value = raw[j];
      if (value == null || segments[j] != segments[i]) continue;
      sum += value;
      count++;
    }
    return count == 0 ? null : sum / count;
  }

  /// Quantil [q] einer sortierten Liste, linear zwischen den Nachbarn.
  static double _quantile(List<double> sorted, double q) {
    final position = (sorted.length - 1) * q;
    final lower = position.floor();
    final upper = position.ceil();
    final share = position - lower;
    return sorted[lower] + (sorted[upper] - sorted[lower]) * share;
  }
}
