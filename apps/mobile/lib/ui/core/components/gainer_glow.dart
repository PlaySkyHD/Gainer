import 'package:flutter/cupertino.dart';

import '../theme.dart';

/// Glow-Fläche (R5 C.5): ein statischer radialer Hellpunkt im Signal oben
/// rechts, auf die gerundete Fläche geschnitten, über `surface` und unter
/// dem Inhalt. Nur wo der Stil ihn zeigt (`style.glow`: Mitternacht dunkel,
/// Sheet und Fenster) und [enabled] gilt; sonst malt die Fläche nichts.
///
/// Der Baum bleibt in jedem Fall gleich, damit ein fokussiertes Textfeld im
/// Inhalt beim Ein- und Ausschalten seine Eingabeverbindung behält (#816).
///
/// Markiert zugleich die Glow-Fläche für `countGlows` (höchstens eine je
/// Screen): Jetzt-Panel und Pausenfenster stecken in genau einem
/// eingeschalteten [GainerGlow]. „Bewegung reduzieren“ ändert nichts, der
/// Glow ist statisch.
class GainerGlow extends StatelessWidget {
  const GainerGlow({
    required this.child,
    this.borderRadius = const BorderRadius.all(
      Radius.circular(GainerRadii.panel),
    ),
    this.enabled = true,
    super.key,
  });

  final Widget child;

  /// Ob die Fläche als Glow gilt. Aus malt sie nichts, lässt [child] aber an
  /// derselben Stelle im Baum.
  final bool enabled;

  /// Rundung der Fläche, auf die der Glow geschnitten wird.
  final BorderRadius borderRadius;

  /// Lage des Hellpunkts: oben rechts.
  static const center = Alignment(0.7, -1);

  /// Radius des Verlaufs relativ zur kürzeren Seite.
  static const radius = 1.1;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final style = colors.style;
    return CustomPaint(
      painter: enabled && style.glow
          ? _GlowPainter(
              color: colors.signal,
              opacity: style.glowOpacity,
              borderRadius: borderRadius,
            )
          : null,
      child: child,
    );
  }
}

class _GlowPainter extends CustomPainter {
  const _GlowPainter({
    required this.color,
    required this.opacity,
    required this.borderRadius,
  });

  final Color color;
  final double opacity;
  final BorderRadius borderRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final gradient = RadialGradient(
      center: GainerGlow.center,
      radius: GainerGlow.radius,
      colors: [
        color.withValues(alpha: opacity),
        color.withValues(alpha: 0),
      ],
    );
    canvas
      ..save()
      ..clipRRect(borderRadius.toRRect(rect))
      ..drawRect(rect, Paint()..shader = gradient.createShader(rect))
      ..restore();
  }

  @override
  bool shouldRepaint(_GlowPainter old) =>
      old.color != color ||
      old.opacity != opacity ||
      old.borderRadius != borderRadius;
}
