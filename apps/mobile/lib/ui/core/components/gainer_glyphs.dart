import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../theme.dart';

/// Gezeichnete Symbole, die den Cupertino-Icons fehlen (Besteck, Hantel).
/// Strichstärke und Größe entsprechen den Cupertino-Icons in der Tableiste.
enum GainerGlyph { forkKnife, dumbbell }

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
    canvas.save();
    canvas.scale(unit);
    switch (glyph) {
      case GainerGlyph.forkKnife:
        _forkKnife(canvas, stroke..strokeWidth = 1.6);
      case GainerGlyph.dumbbell:
        _dumbbell(canvas, stroke..strokeWidth = 1.6);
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

  @override
  bool shouldRepaint(_GlyphPainter oldDelegate) =>
      oldDelegate.glyph != glyph || oldDelegate.color != color;
}
