import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../theme.dart';

/// Gezeichnete Symbole, die den Cupertino-Icons fehlen oder die als Form
/// Bedeutung tragen (Spec 6.1). Alle sind Pfade; die Farbe gibt der
/// Aufrufer vor. Strichstärke und Raster entsprechen den Cupertino-Icons in
/// der Tableiste (24 × 24).
enum GainerGlyph {
  forkKnife,
  dumbbell,

  /// Warnung: Dreieck mit ausgespartem Ausrufezeichen, in `warning`.
  warning,

  /// Fehler: Achteck mit ausgespartem Ausrufezeichen, in `destructive`.
  /// Die Form trägt die Schwere, auch bei Farbfehlsichtigkeit.
  error,

  /// Haken für Quadrate (Satz-Haken, Bestätigung), etwa in `onSignal`.
  squareCheck,

  /// Hohles Dreieck der Waagen-Skala für den Vorwert, Spitze nach unten,
  /// Strich 1,5 pt.
  triangleMarker,

  /// Pfeil am Skalenrand, wenn der Wert außerhalb liegt; zeigt nach rechts.
  arrowEdge,
}

class GainerGlyphIcon extends StatelessWidget {
  const GainerGlyphIcon(this.glyph, {this.size = 24, this.color, super.key});

  final GainerGlyph glyph;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final paintColor =
        color ??
        IconTheme.of(context).color ??
        GainerDesign.colorsOf(context).primaryText;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _GlyphPainter(glyph, paintColor)),
      ),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.glyph, this.color);

  final GainerGlyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / 24;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6 * unit
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.save();
    canvas.scale(unit);
    switch (glyph) {
      case GainerGlyph.forkKnife:
        _forkKnife(canvas, stroke..strokeWidth = 1.6);
      case GainerGlyph.dumbbell:
        _dumbbell(canvas, stroke..strokeWidth = 1.6);
      case GainerGlyph.warning:
        canvas.drawPath(_warning(), fill);
      case GainerGlyph.error:
        canvas.drawPath(_error(), fill);
      case GainerGlyph.squareCheck:
        canvas.drawPath(_check(), stroke..strokeWidth = 2.6);
      case GainerGlyph.triangleMarker:
        // 1,5 pt unabhängig von der Größe.
        canvas.drawPath(_marker(), stroke..strokeWidth = 1.5 / unit);
      case GainerGlyph.arrowEdge:
        canvas.drawPath(_arrow(), stroke..strokeWidth = 2);
    }
    canvas.restore();
  }

  void _forkKnife(Canvas canvas, Paint stroke) {
    // Gabel: drei Zinken, Hals, Stiel.
    for (final x in [5.5, 8.0, 10.5]) {
      canvas.drawLine(Offset(x, 3), Offset(x, 8.5), stroke);
    }
    final neck = Path()
      ..moveTo(5.5, 8.5)
      ..quadraticBezierTo(5.5, 11, 8, 11.5)
      ..quadraticBezierTo(10.5, 11, 10.5, 8.5);
    canvas
      ..drawPath(neck, stroke)
      ..drawLine(const Offset(8, 11.5), const Offset(8, 21), stroke);
    // Messer: Klinge mit Rundung, Stiel.
    final blade = Path()
      ..moveTo(17.5, 21)
      ..lineTo(17.5, 3)
      ..quadraticBezierTo(14, 5.5, 14, 11)
      ..quadraticBezierTo(14, 13, 17.5, 13.5);
    canvas.drawPath(blade, stroke);
  }

  void _dumbbell(Canvas canvas, Paint stroke) {
    canvas.save();
    canvas.translate(12, 12);
    canvas.rotate(-math.pi / 4);
    final fill = Paint()
      ..color = stroke.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke.strokeWidth
      ..strokeJoin = StrokeJoin.round;
    RRect plate(double x, double height) => RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(x, 0), width: 3.2, height: height),
      const Radius.circular(1.4),
    );
    canvas
      ..drawLine(const Offset(-4.4, 0), const Offset(4.4, 0), stroke)
      ..drawRRect(plate(-6.2, 10), fill)
      ..drawRRect(plate(6.2, 10), fill)
      ..drawLine(const Offset(-9.6, 0), const Offset(-8.6, 0), stroke)
      ..drawLine(const Offset(8.6, 0), const Offset(9.6, 0), stroke);
    canvas.restore();
  }

  /// Dreieck mit gerundeten Ecken, Ausrufezeichen ausgespart.
  static Path _warning() => _exclaim(
    _rounded(const [Offset(12, 2), Offset(23, 21), Offset(1, 21)], 2),
    top: 8.5,
    bottom: 14.5,
    dot: 17.6,
  );

  /// Regelmäßiges Achteck mit gerundeten Ecken, Ausrufezeichen ausgespart.
  static Path _error() {
    const radius = 11.2;
    final corners = [
      for (var i = 0; i < 8; i++)
        Offset(
          12 + radius * math.cos(math.pi / 8 + i * math.pi / 4),
          12 + radius * math.sin(math.pi / 8 + i * math.pi / 4),
        ),
    ];
    return _exclaim(_rounded(corners, 1.4), top: 6.2, bottom: 13.2, dot: 16.8);
  }

  /// Spart ein Ausrufezeichen (Strich und Punkt) aus [shape] aus.
  static Path _exclaim(
    Path shape, {
    required double top,
    required double bottom,
    required double dot,
  }) => shape
    ..fillType = PathFillType.evenOdd
    ..addRRect(
      RRect.fromLTRBR(10.9, top, 13.1, bottom, const Radius.circular(1.1)),
    )
    ..addOval(Rect.fromCircle(center: Offset(12, dot), radius: 1.35));

  /// Geschlossenes Vieleck mit um [radius] gerundeten Ecken.
  static Path _rounded(List<Offset> corners, double radius) {
    final path = Path();
    for (var i = 0; i < corners.length; i++) {
      final previous = corners[(i - 1 + corners.length) % corners.length];
      final corner = corners[i];
      final next = corners[(i + 1) % corners.length];
      Offset toward(Offset target) {
        final delta = target - corner;
        return corner + delta / delta.distance * radius;
      }

      final start = toward(previous);
      final end = toward(next);
      if (i == 0) {
        path.moveTo(start.dx, start.dy);
      } else {
        path.lineTo(start.dx, start.dy);
      }
      path.quadraticBezierTo(corner.dx, corner.dy, end.dx, end.dy);
    }
    return path..close();
  }

  static Path _check() => Path()
    ..moveTo(6, 12.5)
    ..lineTo(10, 16.5)
    ..lineTo(18, 7.5);

  static Path _marker() => Path()
    ..moveTo(3, 5)
    ..lineTo(21, 5)
    ..lineTo(12, 19)
    ..close();

  static Path _arrow() => Path()
    ..moveTo(4, 12)
    ..lineTo(19.5, 12)
    ..moveTo(13.5, 6)
    ..lineTo(19.5, 12)
    ..lineTo(13.5, 18);

  @override
  bool shouldRepaint(_GlyphPainter oldDelegate) =>
      oldDelegate.glyph != glyph || oldDelegate.color != color;
}
