import 'package:flutter/cupertino.dart';

import '../theme.dart';
import 'gainer_pressable.dart';

/// Breite von Häkchen bzw. führendem Symbol samt Abstand, damit Raster mit
/// gleich breiten Chips (`GainerDateShortcuts`, Dauer-Vorgaben) die
/// Beschriftung passend messen können.
double gainerChoiceChipLeadingExtent(BuildContext context) =>
    GainerDesign.glyph(context, _leadingSize) + _leadingGap;

/// Innenabstand links und rechts der Beschriftung bzw. des Symbols.
const double gainerChoiceChipPadding = GainerSpacing.s;

const double _leadingSize = 16;
const double _leadingGap = 6;

/// Kante der Fläche; sie liegt innerhalb der 36 pt.
const double _border = 1;

/// Auswahl-Chip (Spec 6.2): 36 pt Fläche in einer 44 pt Trefferfläche,
/// Radius 8, Schrift `buttonCompact`.
///
/// - **Gewählt:** Umkehrung (`accent`-Fläche, Inhalt in `onAccent`) mit
///   führendem Häkchen; das unterscheidet ihn von einer Taste.
/// - **Frei:** Panelfläche mit 1-px-Kante, Text in Textfarbe.
/// - [selected] `null`: kein Auswahl-Chip, sondern eine Taste mit Symbol
///   (etwa die Meta-Chips im Training).
///
/// Einsatz: Datums-Chips im Check-in, Schnellwahl im Pausentimer,
/// Dauer-Vorgaben, Filter. Nie Signal: Auswahl ist Umkehrung.
class GainerChoiceChip extends StatelessWidget {
  const GainerChoiceChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.expand = true,
    this.leadingIcon,
    super.key,
  });

  final String label;

  /// Auswahlzustand; `null` für einen Chip ohne Auswahl.
  final bool? selected;

  /// `null` zeigt den Chip deaktiviert.
  final VoidCallback? onTap;

  /// Im Raster füllt der Chip seine Zelle; in einer Reihe passt er sich an.
  final bool expand;

  /// Führendes Symbol, etwa der Kalender bei „Anderer Tag“. Gewählt steht
  /// dort das Häkchen.
  final IconData? leadingIcon;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final enabled = onTap != null;
    final chosen = selected ?? false;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final foreground = !enabled
        ? colors.disabledText
        : chosen
        ? colors.onAccent
        : colors.primaryText;
    final leading = chosen ? CupertinoIcons.checkmark_alt : leadingIcon;
    final text = Text(
      label,
      textAlign: TextAlign.center,
      style: GainerTypography.buttonCompact.copyWith(
        color: foreground,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (leading != null) ...[
          Icon(
            leading,
            size: GainerDesign.glyph(context, _leadingSize),
            color: foreground,
          ),
          const SizedBox(width: _leadingGap),
        ],
        if (expand) text else Flexible(child: text),
      ],
    );
    // Die Auswahl blendet in 120 ms über; der Druck (Spec 6.1) liegt als
    // Druckschatten zwischen Fläche und Inhalt, damit er nicht mit der
    // Überblendung nachläuft.
    Widget face(BuildContext context, double pressed) => Transform.translate(
      offset: GainerPressFeedback.pressedOffset(context, pressed),
      child: AnimatedContainer(
        duration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        width: expand ? double.infinity : null,
        constraints: const BoxConstraints(minHeight: GainerSizes.chip),
        decoration: BoxDecoration(
          color: chosen ? colors.accent : colors.surface,
          border: Border.all(
            color: chosen ? colors.accent : colors.edge,
            width: _border,
          ),
          borderRadius: BorderRadius.circular(GainerRadii.chip),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: GainerPressFeedback.pressedOverlay(
              colors.pressShade,
              pressed,
            ),
            borderRadius: BorderRadius.circular(GainerRadii.chip - _border),
          ),
          child: Padding(
            // Mit der Kante ergibt das 36 pt bei Textgröße 1.
            padding: const EdgeInsets.symmetric(
              horizontal: gainerChoiceChipPadding - _border,
              vertical: GainerSpacing.xs - _border,
            ),
            // Mittig, ohne in der Höhe zu wachsen.
            child: expand
                ? Center(
                    heightFactor: 1,
                    child: FittedBox(fit: BoxFit.scaleDown, child: content),
                  )
                : content,
          ),
        ),
      ),
    );
    return Padding(
      padding: expand ? const EdgeInsets.all(3) : EdgeInsets.zero,
      child: Semantics(
        button: true,
        selected: selected,
        inMutuallyExclusiveGroup: selected != null ? true : null,
        enabled: enabled,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: GainerKeyPress(
          enabled: enabled,
          builder: (context, pressed, _) => CupertinoButton(
            padding: EdgeInsets.zero,
            minimumSize: const Size.square(GainerSizes.minHit),
            pressedOpacity: null,
            onPressed: onTap,
            child: face(context, pressed),
          ),
        ),
      ),
    );
  }
}
