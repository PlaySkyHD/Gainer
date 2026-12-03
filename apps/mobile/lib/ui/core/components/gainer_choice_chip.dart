import 'package:flutter/cupertino.dart';

import '../theme.dart';
import 'gainer_pressable.dart';
import 'gainer_selection.dart';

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
/// - **Gewählt:** Auswahlform (R5 D.7: Fläche `selectionFill`, Rahmen
///   1,5 pt `selectionFrame`, Inhalt in Textfarbe) mit führendem Häkchen;
///   das unterscheidet ihn von einer Taste.
/// - **Frei:** Panelfläche mit 1-px-Kante, Text in Textfarbe.
/// - [selected] `null`: kein Auswahl-Chip, sondern eine Taste mit Symbol
///   (etwa die Meta-Chips im Training).
/// - [GainerChoiceChip.panel]: Panel-Chip ohne Aktion, der nur einen Zustand
///   zeigt (etwa die Tagesart); gleiche Fläche, keine Taste.
///
/// Einsatz: Datums-Chips im Check-in, Schnellwahl im Pausentimer,
/// Dauer-Vorgaben, Filter. Nie Signal: Auswahl ist Fläche mit Rahmen.
class GainerChoiceChip extends StatelessWidget {
  const GainerChoiceChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.expand = true,
    this.leadingIcon,
    super.key,
  }) : _interactive = true;

  /// Panel-Chip ohne Aktion: Fläche und Kante wie ein freier Chip, Text in
  /// Textfarbe, für VoiceOver ein Text statt einer Taste.
  const GainerChoiceChip.panel({
    required this.label,
    this.leadingIcon,
    this.expand = false,
    super.key,
  }) : selected = null,
       onTap = null,
       _interactive = false;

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

  /// false beim Panel-Chip.
  final bool _interactive;

  bool get _chosen => selected ?? false;

  Color _foreground(GainerColors colors) {
    if (_interactive && onTap == null) return colors.disabledText;
    return colors.primaryText;
  }

  @override
  Widget build(BuildContext context) {
    if (!_interactive) {
      return Semantics(
        container: true,
        label: label,
        excludeSemantics: true,
        child: _face(context, 0),
      );
    }
    final enabled = onTap != null;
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
            child: _face(context, pressed),
          ),
        ),
      ),
    );
  }

  /// Fläche mit Inhalt. Die Auswahl blendet in 120 ms über; der Druck (Spec
  /// 6.1) liegt als Druckschatten zwischen Fläche und Inhalt, damit er nicht
  /// mit der Überblendung nachläuft.
  Widget _face(BuildContext context, double pressed) {
    final colors = GainerDesign.colorsOf(context);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Transform.translate(
      offset: GainerPressFeedback.pressedOffset(context, pressed),
      child: AnimatedContainer(
        duration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        width: expand ? double.infinity : null,
        constraints: const BoxConstraints(minHeight: GainerSizes.chip),
        decoration: BoxDecoration(
          color: _chosen ? colors.selectionFill : colors.surface,
          border: Border.all(
            color: _chosen ? colors.selectionFill : colors.edge,
            width: _border,
          ),
          borderRadius: BorderRadius.circular(GainerRadii.chip),
        ),
        // Der Rahmen liegt innen über der Kante: Die Form behält ihre Größe.
        foregroundDecoration: GainerSelection.frame(
          colors,
          selected: _chosen,
          radius: BorderRadius.circular(GainerRadii.chip),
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
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: _content(context, colors),
                    ),
                  )
                : _content(context, colors),
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, GainerColors colors) {
    final foreground = _foreground(colors);
    final leading = _chosen ? CupertinoIcons.checkmark_alt : leadingIcon;
    final text = Text(
      label,
      textAlign: TextAlign.center,
      style: GainerTypography.buttonCompact.copyWith(
        color: foreground,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    return Row(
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
  }
}
