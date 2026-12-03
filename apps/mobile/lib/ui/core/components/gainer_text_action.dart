import 'package:flutter/cupertino.dart';

import '../theme.dart';
import 'gainer_pressable.dart';

/// Aktionssymbol: SF Symbol in einem Rahmen 20 × 20 (1,5 pt, Radius 5, Spec
/// 5.3). Es macht eine Zeilenaktion ohne Farbe als Aktion erkennbar. Wächst
/// wie SF Symbols mit der Schrift.
class GainerActionGlyph extends StatelessWidget {
  const GainerActionGlyph(this.icon, {this.color, super.key});

  final IconData icon;

  /// Rahmen und Symbol; Standard ist `accent` (Textfarbe).
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tint = color ?? GainerDesign.colorsOf(context).accent;
    final side = GainerDesign.glyph(context, GainerSizes.actionGlyph);
    return Container(
      width: side,
      height: side,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        border: Border.all(color: tint, width: 1.5),
        borderRadius: BorderRadius.circular(GainerRadii.actionGlyph),
      ),
      child: Icon(icon, size: GainerDesign.glyph(context, 13), color: tint),
    );
  }
}

/// Aktion ohne Fläche (Spec 3.4): Zeilenaktion mit vorangestelltem
/// [GainerActionGlyph] („Satz hinzufügen“) oder Verweis mit nachgestelltem
/// Chevron („Alle anzeigen ›“). Beschriftung in Geist 500 (R5 E #6), leiser
/// als Inhaltszeilen in 600; keine Unterstreichung. Zeilenaktionen stehen in
/// Textfarbe, Verweise in Akzenttext (R5 D.4, in Graphit gleich der
/// Textfarbe); die Form trägt die Aktion (Aktionsrahmen bzw. Chevron in
/// Steuerfarbe).
///
/// Die Trefferfläche ist mindestens 44 pt hoch und reicht in einer Spalte
/// über die ganze Zeile. Ohne [onPressed] ist die Aktion blass und für
/// VoiceOver deaktiviert.
class GainerTextAction extends StatelessWidget {
  const GainerTextAction({
    required this.label,
    this.glyph,
    this.chevron = false,
    this.onPressed,
    super.key,
  });

  final String label;

  /// Symbol im Aktionsrahmen vor der Beschriftung (Zeilenaktion).
  final IconData? glyph;

  /// Chevron › nach der Beschriftung (Verweis).
  final bool chevron;

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final enabled = onPressed != null;
    final tint = enabled ? colors.accent : colors.disabledText;
    final labelColor = enabled && chevron ? colors.accentText : tint;
    final icon = glyph;
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          GainerActionGlyph(icon, color: tint),
          const SizedBox(width: GainerSpacing.xs),
        ],
        Flexible(
          child: Text(
            label,
            style: GainerTypography.body.copyWith(
              color: labelColor,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        if (chevron) ...[
          const SizedBox(width: GainerSpacing.xxs),
          Icon(
            CupertinoIcons.chevron_forward,
            size: GainerDesign.glyph(context, 15),
            color: enabled ? colors.control : colors.disabledText,
          ),
        ],
      ],
    );
    return GainerPressable(
      onTap: onPressed,
      semanticLabel: label,
      borderRadius: BorderRadius.circular(GainerRadii.field),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: GainerSizes.minHit),
        // In einer Spalte füllt die Aktion die Zeile, in einer Reihe passt
        // sie sich ihrem Inhalt an.
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          heightFactor: 1,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: GainerSpacing.xxs),
            child: content,
          ),
        ),
      ),
    );
  }
}
