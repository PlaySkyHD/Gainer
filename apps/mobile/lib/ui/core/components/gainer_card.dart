import 'package:flutter/cupertino.dart';

import '../theme.dart';

/// Gerundete Fläche für zusammengehörige Inhalte.
class GainerCard extends StatelessWidget {
  const GainerCard({
    required this.child,
    this.padding = const EdgeInsets.all(GainerSpacing.m),
    this.clip = false,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  /// Schneidet den Inhalt an der Rundung ab, damit die Hervorhebung
  /// gedrückter Zeilen nicht über die Ecken ragt. Nur wo nötig, weil das
  /// Abschneiden eine eigene Ebene kostet.
  final bool clip;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: GainerDesign.colorsOf(context).surface,
        borderRadius: BorderRadius.circular(GainerRadii.card),
      ),
      child: clip
          ? ClipRRect(
              borderRadius: BorderRadius.circular(GainerRadii.card),
              child: Padding(padding: padding, child: child),
            )
          : Padding(padding: padding, child: child),
    );
  }
}
