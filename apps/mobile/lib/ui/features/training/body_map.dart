import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';

import '../../../domain/models/training/body_map_geometry.dart';
import '../../../domain/models/training/muscles.dart';
import '../../core/theme.dart';
import 'contrast_tones.dart';

/// Dunkle Darstellung: Die Fläche ist kaum heller als der Seitengrund.
bool _isDark(GainerColors colors) => colors.surface.computeLuminance() < 0.2;

/// Grundfarbe untrainierter Muskeln, auch im Feld „0“ der Legende: ein
/// ruhiges Grau, gerade kräftig genug, dass die Muskelumrisse zu sehen sind,
/// und in jeder Palette (auch mit „Kontrast erhöhen“) leiser als „wenig“.
Color muscleIdleColor(GainerColors colors, {bool highContrast = false}) =>
    toneAtContrast([
      bodyMapSilhouetteColor(colors),
      colors.secondaryText,
    ], highContrast ? 1.6 : 1.4);

/// Körperumriss hinter den Muskeln: hell der Seitengrund, dunkel eine Stufe
/// heller als die Karte statt Schwarz.
Color bodyMapSilhouetteColor(GainerColors colors) =>
    _isDark(colors) ? colors.elevatedSurface : colors.background;

/// Vorder- und Rückansicht mit eingefärbten Muskelflächen (Design D5).
/// Muskeln ohne Eintrag in [fills] erscheinen in der Grundfarbe.
class BodyMap extends StatelessWidget {
  const BodyMap({
    required this.fills,
    this.onMuscleTap,
    this.semanticLabel,
    super.key,
  });

  final Map<Muscle, Color> fills;
  final ValueChanged<Muscle>? onMuscleTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final tap = onMuscleTap;
    // Mit VoiceOver lässt sich keine Fläche antippen: Jeder eingefärbte Muskel
    // ist deshalb eine eigene Aktion der Karte.
    return Semantics(
      label: semanticLabel,
      image: true,
      customSemanticsActions: tap == null
          ? null
          : {
              for (final muscle in fills.keys)
                CustomSemanticsAction(label: muscle.label): () => tap(muscle),
            },
      child: AspectRatio(
        aspectRatio: _BodyMapGeometry.width / _BodyMapGeometry.height,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final scale = constraints.maxWidth / _BodyMapGeometry.width;
            final painter = CustomPaint(
              size: Size(constraints.maxWidth, constraints.maxHeight),
              painter: _BodyMapPainter(
                fills: fills,
                silhouette: bodyMapSilhouetteColor(colors),
                outline: colors.separator,
                idle: muscleIdleColor(
                  colors,
                  highContrast: MediaQuery.highContrastOf(context),
                ),
              ),
            );
            final onTap = onMuscleTap;
            if (onTap == null) return painter;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (details) {
                final muscle = _BodyMapGeometry.hit(
                  details.localPosition / scale,
                );
                if (muscle != null) onTap(muscle);
              },
              child: painter,
            );
          },
        ),
      ),
    );
  }
}

/// Alle Muskelflächen am Punkt [position] (Koordinaten der Karte bei
/// Maßstab 1, siehe [bodyMapSize]), von oben nach unten.
@visibleForTesting
List<Muscle> bodyMapMusclesAt(Offset position) =>
    _BodyMapGeometry.layersAt(position);

/// Größe der Karte bei Maßstab 1: Vorder- und Rückansicht nebeneinander.
@visibleForTesting
const bodyMapSize = Size(_BodyMapGeometry.width, _BodyMapGeometry.height);

/// Versatz der Rückansicht bei Maßstab 1.
@visibleForTesting
const bodyMapBackOffset = _BodyMapGeometry.figureWidth + _BodyMapGeometry.gap;

class _BodyMapPainter extends CustomPainter {
  _BodyMapPainter({
    required this.fills,
    required this.silhouette,
    required this.outline,
    required this.idle,
  });

  final Map<Muscle, Color> fills;
  final Color silhouette;
  final Color outline;
  final Color idle;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / _BodyMapGeometry.width;
    canvas.save();
    canvas.scale(scale);
    for (final figure in _BodyMapGeometry.figures) {
      canvas.save();
      canvas.translate(figure.offsetX, 0);
      // Erst alle Umrisse, dann alle Flächen: So bleibt nur die Außenkante
      // sichtbar, wo sich Körperteile überlappen.
      final stroke = Paint()
        ..color = outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round;
      final fill = Paint()..color = silhouette;
      for (final part in _BodyMapGeometry.silhouette) {
        canvas.drawPath(part, stroke);
      }
      for (final part in _BodyMapGeometry.silhouette) {
        canvas.drawPath(part, fill);
      }
      for (final (muscle, path) in figure.layers) {
        canvas.drawPath(path, Paint()..color = fills[muscle] ?? idle);
      }
      if (figure.isFront) {
        // Trennlinien im Bauch für die typische Form.
        final line = Paint()
          ..color = silhouette
          ..strokeWidth = 2;
        for (final y in BodyMapGeometry.abdominalLineYs) {
          canvas.drawLine(
            Offset(BodyMapGeometry.abdominalLineStartX, y),
            Offset(BodyMapGeometry.abdominalLineEndX, y),
            line,
          );
        }
      }
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BodyMapPainter old) =>
      !_sameFills(old.fills, fills) ||
      old.silhouette != silhouette ||
      old.outline != outline ||
      old.idle != idle;

  static bool _sameFills(Map<Muscle, Color> a, Map<Muscle, Color> b) {
    if (a.length != b.length) return false;
    for (final MapEntry(:key, :value) in a.entries) {
      if (b[key] != value) return false;
    }
    return true;
  }
}

/// Eine Muskelfläche der Körperkarte.
typedef _Layer = (Muscle, Path);

class _Figure {
  _Figure(this.offsetX, this.isFront, List<_Layer> layers)
    : layers = List.unmodifiable(layers),
      hitOrder = List.unmodifiable(layers.reversed);

  _Figure.of(BodyMapView view)
    : this(view.offsetX, view.isFront, [
        for (final layer in view.layers)
          (layer.muscle, _BodyMapGeometry.layerPath(layer.shapes)),
      ]);

  final double offsetX;
  final bool isFront;

  /// Malreihenfolge, von unten nach oben.
  final List<_Layer> layers;

  /// Treffertest, von oben nach unten: Getroffen ist die sichtbare Fläche.
  final List<_Layer> hitOrder;
}

/// Pfade aus [BodyMapGeometry] (Raster 200 × 430 je Ansicht).
abstract final class _BodyMapGeometry {
  static const figureWidth = BodyMapGeometry.figureWidth;
  static const gap = BodyMapGeometry.gap;
  static const width = BodyMapGeometry.width;
  static const height = BodyMapGeometry.height;

  static final figures = [
    for (final view in BodyMapGeometry.views) _Figure.of(view),
  ];

  static Muscle? hit(Offset position) {
    for (final figure in figures) {
      final local = position.translate(-figure.offsetX, 0);
      for (final (muscle, path) in figure.hitOrder) {
        if (path.contains(local)) return muscle;
      }
    }
    return null;
  }

  static List<Muscle> layersAt(Offset position) => [
    for (final figure in figures)
      for (final (muscle, path) in figure.hitOrder)
        if (path.contains(position.translate(-figure.offsetX, 0))) muscle,
  ];

  /// Körperteile einzeln, weil gespiegelte Formen gegenläufig umlaufen und
  /// sich in einem gemeinsamen Pfad an Überlappungen auslöschen würden.
  static final List<Path> silhouette = [
    for (final shape in BodyMapGeometry.silhouette) _path(shape),
  ];

  /// Eine symmetrische Form direkt, ein gespiegeltes Paar als gemeinsamer Pfad.
  static Path layerPath(List<BodyMapShape> shapes) {
    if (shapes.length == 1) return _path(shapes.single);
    final path = Path();
    for (final shape in shapes) {
      path.addPath(_path(shape), Offset.zero);
    }
    return path;
  }

  static Path _path(BodyMapShape shape) => switch (shape) {
    BodyMapCurve() => _curve(shape),
    BodyMapOval(:final center, :final width, :final height) =>
      Path()..addOval(
        Rect.fromCenter(
          center: Offset(center.x, center.y),
          width: width,
          height: height,
        ),
      ),
  };

  /// Geschlossene Catmull-Rom-Kurve durch alle Punkte.
  static Path _curve(BodyMapCurve curve) {
    final first = curve.points.first;
    final path = Path()..moveTo(first.x, first.y);
    for (final (:c1, :c2, :end) in curve.segments) {
      path.cubicTo(c1.x, c1.y, c2.x, c2.y, end.x, end.y);
    }
    return path..close();
  }
}
