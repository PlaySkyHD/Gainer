import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/physics.dart';

import '../theme.dart';
import 'gainer_scale.dart';
import 'gainer_signal_surface.dart';

/// Kalorienbogen (R5 D.1): 270°, unten 90° offen, Band 12 pt auf Radius
/// 82 pt um den Mittelpunkt `M` (96, 96) einer festen Box 192 × 172. 0 %
/// liegt unten links, 100 % unten rechts.
///
/// - Spur `track`, Füllung `signal`, bei `style.gradient` mit Verlauf
///   `gradientStart` → `signal` über den ganzen Bogen, den die Füllung
///   freilegt. Hell und mit „Kontrast erhöhen“ trägt die Füllung eine
///   1-px-Kontur in `signalEdge` (wie die Leitskala).
/// - Teilstriche 1 × 5 pt in `control` bei 0, 25, 50, 75 und 100 %.
/// - Zeiger: Radialstab 2 pt in `needle` von 72 bis 92 pt, also 4 pt über
///   das Band hinaus, am Ende der Füllung.
/// - [progress] über 1: Füllung voll in `warning` ohne Verlauf, Zeiger bei
///   100 %, die Spur läuft 4 pt Bogenlänge weiter (Kerbe). Keine
///   Signalfläche.
/// - Zeiger und Füllung folgen neuen Werten mit der Feder der Skala; mit
///   [animateFromZero] einmal 450 ms von 0, bei reduzierter Bewegung sofort.
///
/// Die Leitzahl in der Mitte setzt `GainerNutritionSummary`; der Bogen
/// selbst liest nur [semanticsLabel]. [geometry] wählt die Größe: die
/// große für Essen und Kalender, die kompakte für die Übersicht.
class GainerCalorieArc extends StatefulWidget {
  const GainerCalorieArc({
    required this.progress,
    required this.semanticsLabel,
    this.animateFromZero = false,
    this.geometry = GainerCalorieArcGeometry.regular,
    super.key,
  });

  /// Anteil am Ziel; über 1 heißt über dem Ziel.
  final double progress;

  /// Was VoiceOver liest, etwa „1.264 von 2.400 Kilokalorien“.
  final String semanticsLabel;

  /// Beim ersten Öffnen des Tages einmal von 0 an füllen.
  final bool animateFromZero;

  /// Maße des Bogens; Standard ist die große Geometrie (R5 D.1).
  final GainerCalorieArcGeometry geometry;

  /// Feste Größe der großen Box; unten beschnitten, weil der Bogen offen
  /// ist.
  static const size = Size(192, 172);

  /// Mittelpunkt des großen Bogens in der Box.
  static const centre = Offset(96, 96);

  /// Radius der Bandmitte (groß).
  static const radius = 82.0;

  /// Breite von Spur und Füllung (groß).
  static const band = 12.0;

  /// Innerer Bandrand (groß).
  static const innerRadius = radius - band / 2;

  /// Anfang des Bogens: 135° im Uhrzeigersinn ab 3 Uhr.
  static const startAngle = 135 * math.pi / 180;

  /// Umfang des Bogens: 270°.
  static const sweepAngle = 270 * math.pi / 180;

  @override
  State<GainerCalorieArc> createState() => _GainerCalorieArcState();
}

/// Maße eines Kalorienbogens: feste Box, Mittelpunkt `M`, Radius der
/// Bandmitte und Bandbreite. Teilstriche liegen 2 bis 7 pt außerhalb des
/// Bands, der Zeiger ragt 4 pt über beide Bandränder.
@immutable
final class GainerCalorieArcGeometry {
  const GainerCalorieArcGeometry({
    required this.size,
    required this.centre,
    required this.radius,
    required this.band,
  });

  /// Feste Größe der Box; unten beschnitten, weil der Bogen offen ist.
  final Size size;

  /// Mittelpunkt `M` in der Box.
  final Offset centre;

  /// Radius der Bandmitte.
  final double radius;

  /// Breite von Spur und Füllung.
  final double band;

  /// Innerer Bandrand: die Mitte muss mit Luft hineinpassen.
  double get innerRadius => radius - band / 2;

  /// Äußerer Bandrand.
  double get outerRadius => radius + band / 2;

  /// Groß (R5 D.1): Box 192 × 172, Band 12 auf Radius 82 um (96, 96).
  static const regular = GainerCalorieArcGeometry(
    size: GainerCalorieArc.size,
    centre: GainerCalorieArc.centre,
    radius: GainerCalorieArc.radius,
    band: GainerCalorieArc.band,
  );

  /// Kompakt für die Übersicht (Council R4 N5): Box 168 × 144, Band 10 auf
  /// Radius 70 um (84, 84), also 28 pt niedriger als groß.
  static const compact = GainerCalorieArcGeometry(
    size: Size(168, 144),
    centre: Offset(84, 84),
    radius: 70,
    band: 10,
  );

  @override
  bool operator ==(Object other) =>
      other is GainerCalorieArcGeometry &&
      other.size == size &&
      other.centre == centre &&
      other.radius == radius &&
      other.band == band;

  @override
  int get hashCode => Object.hash(size, centre, radius, band);
}

class _GainerCalorieArcState extends State<GainerCalorieArc>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shown = AnimationController.unbounded(
    vsync: this,
  );
  bool _started = false;

  double get _target => widget.progress.clamp(0, 1).toDouble();

  bool _reduceMotion() => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (widget.animateFromZero && !_reduceMotion()) {
      _shown.value = 0;
      _shown.animateTo(
        _target,
        duration: GainerScale.fillFromZero,
        curve: Curves.easeOutCubic,
      );
    } else {
      _shown.value = _target;
    }
  }

  @override
  void didUpdateWidget(GainerCalorieArc oldWidget) {
    super.didUpdateWidget(oldWidget);
    final target = _target;
    if (target == oldWidget.progress.clamp(0, 1)) return;
    if (_reduceMotion()) {
      _shown.value = target;
      return;
    }
    _shown.animateWith(
      SpringSimulation(
        GainerScale.spring,
        _shown.value,
        target,
        _shown.velocity,
      ),
    );
  }

  @override
  void dispose() {
    _shown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final exceeded = widget.progress > 1;
    final gradient = !exceeded && colors.style.gradient;
    Widget arc = SizedBox.fromSize(
      size: widget.geometry.size,
      child: AnimatedBuilder(
        animation: _shown,
        builder: (context, _) => CustomPaint(
          painter: _ArcPainter(
            progress: _shown.value.clamp(0, 1).toDouble(),
            exceeded: exceeded,
            geometry: widget.geometry,
            colors: _ArcColors(
              track: colors.track,
              fill: exceeded ? colors.warning : colors.signal,
              gradientStart: gradient ? colors.gradientStart : null,
              // Die Kontur gilt nur für die Signalfüllung und ist dunkel
              // ohne „Kontrast erhöhen“ gleich dem Signal, also unsichtbar.
              edge: !exceeded && colors.signalEdge != colors.signal
                  ? colors.signalEdge
                  : null,
              needle: colors.needle,
              tick: colors.control,
            ),
          ),
        ),
      ),
    );
    if (!exceeded) {
      arc = GainerSignalSurface(kind: GainerSignalKind.progress, child: arc);
    }
    return Semantics(
      container: true,
      label: widget.semanticsLabel,
      excludeSemantics: true,
      child: arc,
    );
  }
}

/// Farben einer Zeichnung des Bogens.
@immutable
class _ArcColors {
  const _ArcColors({
    required this.track,
    required this.fill,
    required this.gradientStart,
    required this.edge,
    required this.needle,
    required this.tick,
  });

  final Color track;
  final Color fill;

  /// Anfang des Verlaufs; null ohne Verlauf.
  final Color? gradientStart;

  /// Kontur der Signalfüllung; null ohne sichtbare Kontur.
  final Color? edge;
  final Color needle;
  final Color tick;

  @override
  bool operator ==(Object other) =>
      other is _ArcColors &&
      other.track == track &&
      other.fill == fill &&
      other.gradientStart == gradientStart &&
      other.edge == edge &&
      other.needle == needle &&
      other.tick == tick;

  @override
  int get hashCode =>
      Object.hash(track, fill, gradientStart, edge, needle, tick);
}

class _ArcPainter extends CustomPainter {
  const _ArcPainter({
    required this.progress,
    required this.exceeded,
    required this.geometry,
    required this.colors,
  });

  /// Angezeigter Anteil 0 bis 1.
  final double progress;
  final bool exceeded;
  final GainerCalorieArcGeometry geometry;
  final _ArcColors colors;

  static const _start = GainerCalorieArc.startAngle;
  static const _sweep = GainerCalorieArc.sweepAngle;

  /// Abstand der Teilstriche vom äußeren Bandrand und ihre Länge.
  static const _tickGap = 2.0;
  static const _tickLength = 5.0;

  Offset get _centre => geometry.centre;
  double get _radius => geometry.radius;
  double get _band => geometry.band;

  /// Kerbe über dem Ziel: 4 pt Bogenlänge.
  double get _notch => GainerScale.notch / _radius;

  /// Teilstriche: radial 2 bis 7 pt außerhalb des Bands (groß 90 bis 95 pt),
  /// 1 pt breit.
  double get _tickInner => geometry.outerRadius + _tickGap;
  double get _tickOuter => _tickInner + _tickLength;

  /// Zeiger: radial 4 pt über beide Bandränder (groß 72 bis 92 pt), 2 pt
  /// breit.
  double get _needleInner => geometry.innerRadius - GainerSizes.needleOverhang;
  double get _needleOuter => geometry.outerRadius + GainerSizes.needleOverhang;

  Rect get _bandRect => Rect.fromCircle(center: _centre, radius: _radius);

  /// Winkel bei Anteil [share].
  static double _angle(double share) => _start + _sweep * share;

  Offset _point(double angle, double radius) =>
      _centre + Offset(math.cos(angle), math.sin(angle)) * radius;

  @override
  void paint(Canvas canvas, Size size) {
    _paintTrack(canvas);
    final shown = exceeded ? 1.0 : progress;
    _paintFill(canvas, shown);
    _paintTicks(canvas);
    _paintNeedle(canvas, shown);
  }

  void _paintTrack(Canvas canvas) {
    canvas.drawArc(
      _bandRect,
      _start,
      exceeded ? _sweep + _notch : _sweep,
      false,
      _stroke(colors.track, _band),
    );
  }

  void _paintFill(Canvas canvas, double shown) {
    if (shown <= 0) return;
    final sweep = _sweep * shown;
    final paint = _stroke(colors.fill, _band);
    final start = colors.gradientStart;
    if (start != null) {
      // Der Verlauf liegt über dem ganzen Bogen; die Füllung legt ihn frei.
      paint.shader = SweepGradient(
        endAngle: _sweep,
        colors: [start, colors.fill],
        transform: const GradientRotation(_start),
      ).createShader(_bandRect);
    }
    canvas.drawArc(_bandRect, _start, sweep, false, paint);
    final edge = colors.edge;
    if (edge != null) _paintEdge(canvas, edge, sweep);
  }

  /// 1-px-Kontur an Innen- und Außenkante und am Anfang der Füllung.
  void _paintEdge(Canvas canvas, Color edge, double sweep) {
    final paint = _stroke(edge, 1);
    for (final radius in [
      _radius - _band / 2 + 0.5,
      _radius + _band / 2 - 0.5,
    ]) {
      canvas.drawArc(
        Rect.fromCircle(center: _centre, radius: radius),
        _start,
        sweep,
        false,
        paint,
      );
    }
    final angle = _start + 0.5 / _radius;
    canvas.drawLine(
      _point(angle, _radius - _band / 2),
      _point(angle, _radius + _band / 2),
      paint,
    );
  }

  void _paintTicks(Canvas canvas) {
    final paint = _stroke(colors.tick, GainerSizes.tick.width);
    for (var i = 0; i <= 4; i++) {
      final angle = _angle(i / 4);
      canvas.drawLine(
        _point(angle, _tickInner),
        _point(angle, _tickOuter),
        paint,
      );
    }
  }

  void _paintNeedle(Canvas canvas, double shown) {
    final angle = _angle(shown);
    canvas.drawLine(
      _point(angle, _needleInner),
      _point(angle, _needleOuter),
      _stroke(colors.needle, GainerSizes.needleWidth),
    );
  }

  static Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.butt;

  @override
  bool shouldRepaint(_ArcPainter old) =>
      old.progress != progress ||
      old.exceeded != exceeded ||
      old.geometry != geometry ||
      old.colors != colors;
}
