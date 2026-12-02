import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';

import '../theme.dart';

/// Anzeigefenster (Spec 5.1, 6.1): immer dunkle, schwebende Fläche für das,
/// was gerade läuft. Nutzer sind Pausenleiste, minimiertes Training und die
/// Bestätigung; das Pausentimer-Sheet nutzt den Sheet-Rahmen mit
/// `GainerSheetSurface.window`.
///
/// Setzt `GainerDesign.window` (Fensterpalette, mit „Kontrast erhöhen“ die
/// HC-Fassung, dunkle Statusfarben): Fläche `background` zu 96 % mit
/// Unschärfe 20, 1-px `edge`, Radius 20 und Schatten `floating` der Seite.
/// Zum Bildschirmrand hält es [margin] (10 pt).
class GainerDisplayWindow extends StatelessWidget {
  const GainerDisplayWindow({
    required this.child,
    this.padding = EdgeInsets.zero,
    this.margin = const EdgeInsets.symmetric(horizontal: edgeMargin),
    this.radius = GainerRadii.window,
    this.top = false,
    super.key,
  });

  final Widget child;

  /// Innenabstand des Inhalts.
  final EdgeInsetsGeometry padding;

  /// Abstand zum Bildschirm.
  final EdgeInsetsGeometry margin;

  /// Eckradius; die Bestätigung nutzt 12.
  final double radius;

  /// Schwebt oben (Bestätigung oben oder unter dem Sheet-Kopf): Der
  /// Schatten fällt dann nach unten (`GainerShadows.floatingTop`).
  final bool top;

  /// Deckkraft der Fensterfläche.
  static const opacity = 0.96;

  /// Unschärfe des Hintergrunds.
  static const blur = 20.0;

  /// Abstand zum Bildschirmrand.
  static const edgeMargin = 10.0;

  @override
  Widget build(BuildContext context) {
    // Der Schatten richtet sich nach der Seite unter dem Fenster.
    final page =
        MediaQuery.maybePlatformBrightnessOf(context) ?? Brightness.light;
    final shape = BorderRadius.circular(radius);
    return Padding(
      padding: margin,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: shape,
          boxShadow: top
              ? GainerShadows.floatingTop(page)
              : GainerShadows.floating(page),
        ),
        child: GainerDesign.window(
          context: context,
          child: Builder(
            builder: (context) {
              final colors = GainerDesign.colorsOf(context);
              return ClipRRect(
                borderRadius: shape,
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.background.withValues(alpha: opacity),
                      border: Border.all(color: colors.edge),
                      borderRadius: shape,
                    ),
                    child: Padding(padding: padding, child: child),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
