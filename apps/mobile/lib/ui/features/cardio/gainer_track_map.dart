import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../../domain/models/cardio/gps_track.dart';
import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'cardio_track_map_data.dart';

export 'cardio_track_map_data.dart' show GainerTrackMapMarker;

/// Was die Karte zeigt: die laufende Strecke oder eine gespeicherte.
enum GainerTrackMapMode {
  /// Linie, aktuelle Position; folgt ihr bis zum ersten Verschieben.
  live,

  /// Linie nach Tempo gefärbt, Kilometermarken, Start und Ziel.
  detail,
}

/// Streckenkarte (#823): auf iOS die Plattformansicht `gainer/track-map`
/// (`MKMapView`), sonst (Tests, Goldens) und nach `loadFailed` die Linie als
/// Flutter-Zeichnung auf leerem Grund.
///
/// Live hängt neue Punkte per `append` an, sobald [points] wächst; nach
/// `userMoved` steht „Zurück zur Position“ in der Karte. Mit [fallbackNotice]
/// steht der Text unter der Zeichnung, solange keine Karte geladen ist.
class GainerTrackMap extends StatefulWidget {
  const GainerTrackMap({
    required this.mode,
    required this.points,
    this.segmentStarts = const [],
    this.tempo,
    this.markers = const [],
    this.interactive = false,
    this.aspectRatio,
    this.fallbackNotice,
    this.onTap,
    this.semanticsLabel = 'Karte der Strecke',
    super.key,
  });

  final GainerTrackMapMode mode;

  /// Punkte der Strecke; live wächst die Liste.
  final List<GpsTrackPoint> points;

  /// Indizes, an denen nach einer Pause ein neues Segment beginnt.
  final List<int> segmentStarts;

  /// Nur Detail: je Punkt die Lage des Tempos (0 langsam bis 1 schnell).
  final List<double>? tempo;

  final List<GainerTrackMapMarker> markers;

  /// Verschieben und Zoomen in der Karte; ohne Gesten bekommt [onTap] das
  /// Antippen (Vollbild).
  final bool interactive;

  /// Seitenverhältnis der Karte; null füllt den Platz.
  final double? aspectRatio;

  /// Text unter der Zeichnung, solange die Karte fehlt (live: „Karte ohne
  /// Verbindung. Die Aufzeichnung läuft weiter.“).
  final String? fallbackNotice;
  final VoidCallback? onTap;
  final String semanticsLabel;

  /// Name der Plattformansicht und Präfix des Methodenkanals.
  static const viewType = 'gainer/track-map';

  /// Tests: true erzwingt die Plattformansicht, false die Zeichnung. Ohne
  /// Wert gilt die Plattformansicht nur auf iOS.
  @visibleForTesting
  static bool? debugUseNativeMap;

  static bool get usesNativeMap =>
      debugUseNativeMap ?? (!kIsWeb && Platform.isIOS);

  /// Farbe eines Tempos zwischen langsam ([GainerColors.info]) und schnell
  /// (Textfarbe). Signal bleibt Flächen für Aktion und Fortschritt
  /// vorbehalten; Textfarbe hebt sich auf heller und dunkler Karte ab.
  static Color tempoColor(GainerColors colors, double fraction) =>
      Color.lerp(colors.info, colors.primaryText, fraction)!;

  @override
  State<GainerTrackMap> createState() => _GainerTrackMapState();
}

class _GainerTrackMapState extends State<GainerTrackMap> {
  MethodChannel? _channel;

  /// Punkte, die die Plattformansicht schon hat.
  int _sent = 0;

  /// Die Karte hat einen Ladefehler gemeldet; bis `loadFinished` gilt die
  /// Zeichnung.
  bool _loadFailed = false;

  /// Live: Der Nutzer hat die Karte verschoben; sie folgt nicht mehr.
  bool _moved = false;

  Map<String, Object>? _creationParams;

  /// Farben, mit denen [_creationParams] die Detail-Linie färben. Die
  /// Plattformansicht nimmt sie nur beim Anlegen; wechseln sie (Hell/Dunkel),
  /// entsteht die Ansicht neu.
  (Color, Color)? _paramsPalette;

  /// Schlüssel der Plattformansicht; steigt mit jeder neu angelegten.
  int _viewGeneration = 0;

  @override
  void didUpdateWidget(GainerTrackMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.mode == GainerTrackMapMode.live) _appendNewPoints();
  }

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  bool get _drawn => !GainerTrackMap.usesNativeMap || _loadFailed;

  Map<String, Object> _params(GainerColors colors) {
    final points = widget.points;
    _sent = points.length;
    final tempo = widget.tempo;
    return {
      'mode': widget.mode.name,
      'latitudesE6': Int32List.fromList([for (final p in points) p.latitudeE6]),
      'longitudesE6': Int32List.fromList([
        for (final p in points) p.longitudeE6,
      ]),
      'segmentStarts': Int32List.fromList(widget.segmentStarts),
      if (widget.mode == GainerTrackMapMode.detail &&
          tempo != null &&
          tempo.length == points.length)
        'colors': Int64List.fromList([
          for (final t in tempo)
            GainerTrackMap.tempoColor(colors, t).toARGB32(),
        ]),
      'markers': [for (final marker in widget.markers) marker.toPlatform()],
      'interactive': widget.interactive,
    };
  }

  void _onCreated(int id) {
    final channel = MethodChannel('${GainerTrackMap.viewType}/$id');
    _channel = channel;
    channel.setMethodCallHandler(_onCall);
    if (widget.mode == GainerTrackMapMode.live) _appendNewPoints();
  }

  Future<void> _onCall(MethodCall call) async {
    if (!mounted) return;
    switch (call.method) {
      case 'loadFailed':
        setState(() => _loadFailed = true);
      case 'loadFinished':
        setState(() => _loadFailed = false);
      case 'userMoved':
        if (widget.mode == GainerTrackMapMode.live) {
          setState(() => _moved = true);
        }
    }
  }

  void _appendNewPoints() {
    final channel = _channel;
    final points = widget.points;
    if (channel == null || points.length <= _sent) return;
    final from = _sent;
    final fresh = points.sublist(from);
    _sent = points.length;
    channel
        .invokeMethod<void>('append', {
          'latitudesE6': Int32List.fromList([
            for (final p in fresh) p.latitudeE6,
          ]),
          'longitudesE6': Int32List.fromList([
            for (final p in fresh) p.longitudeE6,
          ]),
          'segmentStarts': Int32List.fromList([
            for (final start in widget.segmentStarts)
              if (start >= from) start,
          ]),
        })
        .catchError((Object _) {
          // Eine verworfene Ansicht nimmt nichts mehr an; die Strecke
          // läuft im Recorder weiter.
        });
  }

  Future<void> _recenter() async {
    setState(() => _moved = false);
    try {
      await _channel?.invokeMethod<void>('recenter');
    } on Object {
      // Ohne Antwort bleibt die Karte, wo sie ist.
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final drawn = _drawn;
    Widget box = ClipRRect(
      borderRadius: BorderRadius.circular(GainerRadii.panel),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (GainerTrackMap.usesNativeMap) _native(colors),
          if (drawn)
            ColoredBox(
              key: const ValueKey('gainer-track-map-drawing'),
              color: colors.elevatedSurface,
              child: CustomPaint(
                painter: GainerTrackPainter(
                  points: widget.points,
                  segmentStarts: widget.segmentStarts,
                  tempo: widget.tempo,
                  markers: widget.markers,
                  showPosition: widget.mode == GainerTrackMapMode.live,
                  colors: colors,
                  textScaler: MediaQuery.textScalerOf(context)
                      .clamp(maxScaleFactor: 1.3),
                ),
              ),
            ),
          if (_moved && !drawn)
            Positioned(
              left: GainerSpacing.s,
              right: GainerSpacing.s,
              bottom: GainerSpacing.s,
              child: Center(
                child: GainerPillButton(
                  key: const ValueKey('gainer-track-map-recenter'),
                  label: 'Zurück zur Position',
                  icon: CupertinoIcons.location_fill,
                  variant: GainerPillVariant.tonal,
                  compact: true,
                  onPressed: _recenter,
                ),
              ),
            ),
        ],
      ),
    );
    box = Semantics(
      container: true,
      label: widget.semanticsLabel,
      button: widget.onTap != null,
      onTap: widget.onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: box,
      ),
    );
    final ratio = widget.aspectRatio;
    if (ratio != null) box = AspectRatio(aspectRatio: ratio, child: box);
    final notice = widget.fallbackNotice;
    if (notice == null || !drawn) return box;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        box,
        const SizedBox(height: GainerSpacing.xs),
        Text(
          notice,
          key: const ValueKey('gainer-track-map-offline'),
          style: GainerTypography.footnote.copyWith(
            color: colors.secondaryText,
          ),
        ),
      ],
    );
  }

  Widget _native(GainerColors colors) {
    final palette = widget.mode == GainerTrackMapMode.detail
        ? (colors.info, colors.primaryText)
        : null;
    if (_creationParams != null && palette != _paramsPalette) {
      _channel?.setMethodCallHandler(null);
      _channel = null;
      _creationParams = null;
      _viewGeneration++;
    }
    _paramsPalette = palette;
    final params = _creationParams ??= _params(colors);
    return UiKitView(
      key: ValueKey(_viewGeneration),
      viewType: GainerTrackMap.viewType,
      creationParams: params,
      creationParamsCodec: const StandardMessageCodec(),
      onPlatformViewCreated: _onCreated,
      // Interaktiv bekommt die Karte jede Geste; sonst geht das Antippen an
      // Flutter (Vollbild).
      gestureRecognizers: widget.interactive
          ? const <Factory<OneSequenceGestureRecognizer>>{
              Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new),
            }
          : const <Factory<OneSequenceGestureRecognizer>>{},
      // Ohne Gesten nimmt die Karte keine Berührung an; sonst gewänne sie
      // die Geste und das Antippen erreichte Flutter nie.
      hitTestBehavior: widget.interactive
          ? PlatformViewHitTestBehavior.opaque
          : PlatformViewHitTestBehavior.transparent,
    );
  }
}

/// Zeichnet eine Strecke ohne Kartengrund: Linie je Segment (Detail nach
/// Tempo gefärbt), Start als Ring, Ziel als Quadrat, Kilometermarken mit
/// Zahl und live die aktuelle Position als Punkt.
class GainerTrackPainter extends CustomPainter {
  GainerTrackPainter({
    required this.points,
    required this.segmentStarts,
    required this.colors,
    required this.textScaler,
    this.tempo,
    this.markers = const [],
    this.showPosition = false,
  }) : _count = points.length;

  final List<GpsTrackPoint> points;
  final List<int> segmentStarts;
  final List<double>? tempo;
  final List<GainerTrackMapMarker> markers;
  final bool showPosition;
  final GainerColors colors;
  final TextScaler textScaler;

  /// Länge bei der Erstellung; live wächst [points] in derselben Liste.
  final int _count;

  /// Rand um die Linie.
  static const padding = 20.0;
  static const lineWidth = 4.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (_count == 0) return;
    final project = _Projection.fit(points.take(_count), size, padding);
    _paintLine(canvas, project);
    for (final marker in markers) {
      _paintMarker(canvas, project, marker);
    }
    if (showPosition) _paintPosition(canvas, project(points[_count - 1]));
  }

  void _paintLine(Canvas canvas, _Projection project) {
    final starts = segmentStarts.toSet();
    final tempo = this.tempo;
    final colored = tempo != null && tempo.length >= _count;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = lineWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = colors.primaryText;
    if (colored) {
      for (var i = 1; i < _count; i++) {
        if (starts.contains(i)) continue;
        paint.color = GainerTrackMap.tempoColor(colors, tempo[i]);
        canvas.drawLine(project(points[i - 1]), project(points[i]), paint);
      }
      return;
    }
    final path = Path();
    for (var i = 0; i < _count; i++) {
      final offset = project(points[i]);
      if (i == 0 || starts.contains(i)) {
        path.moveTo(offset.dx, offset.dy);
      } else {
        path.lineTo(offset.dx, offset.dy);
      }
    }
    canvas.drawPath(path, paint);
    // Ein einzelner Punkt erscheint als Punkt.
    if (_count == 1) {
      canvas.drawCircle(
        project(points.first),
        lineWidth / 2,
        paint..style = PaintingStyle.fill,
      );
    }
  }

  void _paintMarker(
    Canvas canvas,
    _Projection project,
    GainerTrackMapMarker marker,
  ) {
    final at = project.latLon(marker.latitudeE6, marker.longitudeE6);
    if (marker.isStart) {
      canvas
        ..drawCircle(at, 7, Paint()..color = colors.surface)
        ..drawCircle(
          at,
          6,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = colors.primaryText,
        );
      return;
    }
    if (marker.isFinish) {
      final square = Rect.fromCenter(center: at, width: 12, height: 12);
      canvas
        ..drawRect(square.inflate(1.5), Paint()..color = colors.surface)
        ..drawRect(square, Paint()..color = colors.primaryText);
      return;
    }
    _paintKilometer(canvas, at, marker.label);
  }

  void _paintKilometer(Canvas canvas, Offset at, String label) {
    final text = TextPainter(
      text: TextSpan(
        text: label,
        style: GainerTypography.caption.copyWith(
          color: colors.onAccent,
          fontWeight: FontWeight.w600,
        ),
      ),
      textScaler: textScaler,
      textDirection: TextDirection.ltr,
    )..layout();
    final radius = math.max(text.width, text.height) / 2 + 3;
    canvas
      ..drawCircle(at, radius + 1.5, Paint()..color = colors.surface)
      ..drawCircle(at, radius, Paint()..color = colors.primaryText);
    text
      ..paint(canvas, at - Offset(text.width / 2, text.height / 2))
      ..dispose();
  }

  void _paintPosition(Canvas canvas, Offset at) {
    canvas
      ..drawCircle(at, 9, Paint()..color = colors.surface)
      ..drawCircle(at, 7, Paint()..color = colors.primaryText);
  }

  @override
  bool shouldRepaint(GainerTrackPainter oldDelegate) =>
      oldDelegate._count != _count ||
      !identical(oldDelegate.points, points) ||
      !identical(oldDelegate.tempo, tempo) ||
      !identical(oldDelegate.markers, markers) ||
      oldDelegate.showPosition != showPosition ||
      oldDelegate.colors != colors ||
      oldDelegate.textScaler != textScaler;
}

/// Gleichabstandsprojektion um die Mitte der Strecke, eingepasst in die
/// Fläche; Norden oben.
class _Projection {
  _Projection._(this._scale, this._origin, this._center, this._cosLat);

  factory _Projection.fit(
    Iterable<GpsTrackPoint> points,
    Size size,
    double padding,
  ) {
    var minLat = 1 << 30;
    var maxLat = -(1 << 30);
    var minLon = 1 << 30;
    var maxLon = -(1 << 30);
    for (final p in points) {
      minLat = math.min(minLat, p.latitudeE6);
      maxLat = math.max(maxLat, p.latitudeE6);
      minLon = math.min(minLon, p.longitudeE6);
      maxLon = math.max(maxLon, p.longitudeE6);
    }
    final centerLat = (minLat + maxLat) / 2;
    final centerLon = (minLon + maxLon) / 2;
    final cosLat = math.cos(centerLat / 1e6 * math.pi / 180);
    final width = math.max(1.0, (maxLon - minLon) * cosLat);
    final height = math.max(1.0, (maxLat - minLat).toDouble());
    final room = Size(
      math.max(1, size.width - 2 * padding),
      math.max(1, size.height - 2 * padding),
    );
    final scale = math.min(room.width / width, room.height / height);
    return _Projection._(
      scale,
      Offset(centerLon, centerLat),
      size.center(Offset.zero),
      cosLat,
    );
  }

  final double _scale;
  final Offset _origin;
  final Offset _center;
  final double _cosLat;

  Offset call(GpsTrackPoint point) =>
      latLon(point.latitudeE6, point.longitudeE6);

  Offset latLon(int latitudeE6, int longitudeE6) => Offset(
    _center.dx + (longitudeE6 - _origin.dx) * _cosLat * _scale,
    _center.dy - (latitudeE6 - _origin.dy) * _scale,
  );
}

/// Legende der Tempo-Färbung: Verlauf, darunter „langsamer“ links und
/// „schneller“ rechts.
class GainerTrackTempoLegend extends StatelessWidget {
  const GainerTrackTempoLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final style = GainerTypography.caption.copyWith(
      color: colors.secondaryText,
    );
    return Semantics(
      label: 'Farbe der Linie: langsamer bis schneller',
      excludeSemantics: true,
      child: Column(
        key: const ValueKey('gainer-track-legend'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 6,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(3),
              gradient: LinearGradient(
                colors: [
                  GainerTrackMap.tempoColor(colors, 0),
                  GainerTrackMap.tempoColor(colors, 1),
                ],
              ),
            ),
          ),
          const SizedBox(height: GainerSpacing.xxs),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: Text('langsamer', style: style)),
              const SizedBox(width: GainerSpacing.s),
              Flexible(
                child: Text(
                  'schneller',
                  style: style,
                  textAlign: TextAlign.end,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
