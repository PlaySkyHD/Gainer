import 'package:flutter/cupertino.dart';

import '../theme.dart';
import 'gainer_section_header.dart';

/// Panel (Spec 6.2): Inhaltsgruppe auf der Panelfläche, die sich kaum von
/// der Seite abhebt; eine 1-px-Kante grenzt sie ab. Radius 12, kein
/// Schatten. Der Klassenname bleibt `GainerCard`.
class GainerCard extends StatelessWidget {
  const GainerCard({
    required this.child,
    this.padding = GainerSpacing.panelPadding,
    this.clip = false,
    this.header,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  /// Kopfzeile über [child], etwa „HEUTE · TRAINING“ mit „…“ rechts.
  final GainerPanelHeader? header;

  /// Schneidet den Inhalt an der Rundung ab, damit die Hervorhebung
  /// gedrückter Zeilen nicht über die Ecken ragt. Nur wo nötig, weil das
  /// Abschneiden eine eigene Ebene kostet.
  final bool clip;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final radius = BorderRadius.circular(GainerRadii.panel);
    final head = header;
    final content = Padding(
      padding: padding,
      child: head == null
          ? child
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                head,
                const SizedBox(height: GainerSpacing.xs),
                child,
              ],
            ),
    );
    return Container(
      decoration: BoxDecoration(color: colors.surface, borderRadius: radius),
      // Die Kante liegt über dem Inhalt: Eine gedrückte Zeile verdeckt sie
      // nicht, und das Panel wird dadurch nicht größer.
      foregroundDecoration: BoxDecoration(
        border: Border.all(color: colors.edge),
        borderRadius: radius,
      ),
      child: clip ? ClipRRect(borderRadius: radius, child: content) : content,
    );
  }
}

/// Kopfzeile eines Panels: links die Kennung, rechts ein Chip, ein Wert, ein
/// Chevron oder eine Werkzeugtaste („…“ als 36-pt-Fläche mit 44 pt
/// Trefferfläche, `GainerMenuButton(plain: true)`). Ein Text, der die
/// Kennungsregel nicht erfüllt, fällt auf Geist `footnote` zurück
/// (`gainerPanelKennung`).
class GainerPanelHeader extends StatelessWidget {
  const GainerPanelHeader({required this.kennung, this.trailing, super.key});

  final String kennung;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final end = trailing;
    return Row(
      children: [
        Expanded(child: gainerPanelKennung(context, kennung)),
        if (end != null) ...[const SizedBox(width: GainerSpacing.xs), end],
      ],
    );
  }
}
