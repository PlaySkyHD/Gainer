import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../theme.dart';
import 'gainer_error_text.dart';
import 'gainer_scale.dart';

/// Die drei Makros in fester Reihenfolge: Protein · Kohlenhydrate · Fett.
enum GainerMacro {
  protein,
  carbohydrate,
  fat;

  /// Domänenfarbe des Makros in [colors]; nie Text, Symbol, Taste, Auswahl
  /// oder Status (R5 D.2).
  Color colorIn(GainerColors colors) => switch (this) {
    GainerMacro.protein => colors.protein,
    GainerMacro.carbohydrate => colors.carbohydrate,
    GainerMacro.fat => colors.fat,
  };
}

/// Ein Makro der Zusammenfassung: Name, Wert „105 / 165 g“, Anteil am Ziel
/// und kurzer Rest. [macro] ordnet ihm seine Domänenfarbe zu; ohne Angabe
/// gilt die Position in der Zusammenfassung (Protein, Kohlenhydrate, Fett).
@immutable
class GainerMacroValue {
  const GainerMacroValue({
    required this.name,
    required this.value,
    this.target,
    this.exceeded = false,
    this.remaining,
    this.macro,
  });

  final String name;

  /// Fertig formatierter Wert, etwa „105 / 165 g“ oder „105 g“.
  final String value;

  /// Anteil am Ziel; über 1 heißt über dem Ziel. Ohne Ziel entfällt der
  /// Balken.
  final double? target;
  final bool exceeded;

  /// Kurzer Rest unter dem Balken, etwa „noch 60 g“ oder „12 g über Ziel“.
  final String? remaining;

  /// Welches Makro; ohne Angabe die Position in der Zusammenfassung.
  final GainerMacro? macro;
}

/// Farbmarke eines Makros (R5 D.2): 8 × 8 pt, Radius 2, in der
/// Domänenfarbe. Rein dekorativ: VoiceOver liest nur den Namen daneben.
class GainerMacroDot extends StatelessWidget {
  const GainerMacroDot(this.macro, {super.key});

  final GainerMacro macro;

  /// Kantenlänge der Marke.
  static const size = 8.0;

  /// Abstand zum Namen.
  static const gap = 6.0;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: macro.colorIn(colors),
          borderRadius: const BorderRadius.all(Radius.circular(2)),
        ),
      ),
    );
  }
}

/// Makrobalken mit Farbmarke (R5 D.2):
///
/// - Kopfzeile: Farbmarke, Name in `label` Sekundärtext, rechts der Wert
///   „105 / 165 g“ in `value` 600 Textfarbe mit Ziffern fester Breite;
///   reicht die Breite nicht, rückt der Wert darunter. Mit [stacked] (drei
///   Spalten) steht der Wert immer unter dem Namen, damit alle Makros mit
///   und ohne Ziel im selben Raster stehen.
/// - Balken: Spur 6 pt, Füllung in der Makrofarbe, Zeiger 2 × 14
///   (`GainerScaleEmphasis.macro`).
/// - Rest: Protein „noch 60 g“ hervorgehoben in `footnote` 600 Textfarbe,
///   Kohlenhydrate und Fett in `footnote` 500 Sekundärtext; „Ziel erreicht“
///   in Sekundärtext.
/// - Über dem Ziel: Füllung in Warnfarbe mit Kerbe und
///   `GainerWarningText('12 g über Ziel')`; die Farbmarke bleibt.
///
/// Farbe nie allein: Name, Reihenfolge, Wert und Warnsymbol tragen die
/// Information. VoiceOver liest „Protein, 105 / 165 g, noch 60 g“.
class GainerMacroBar extends StatelessWidget {
  const GainerMacroBar({
    required this.macro,
    required this.value,
    this.stacked = false,
    super.key,
  });

  final GainerMacro macro;
  final GainerMacroValue value;

  /// Wert immer unter dem Namen statt rechts daneben (Spaltenlayout der
  /// Zusammenfassung).
  final bool stacked;

  /// Rest, der nicht hervorgehoben wird.
  static const goalReached = 'Ziel erreicht';

  /// Schrift des Namens.
  static const nameStyle = GainerTypography.label;

  /// Schrift des Werts.
  static final valueStyle = GainerTypography.value.copyWith(
    fontWeight: FontWeight.w600,
  );

  /// Breite von Farbmarke und Abstand vor dem Namen.
  static const markExtent = GainerMacroDot.size + GainerMacroDot.gap;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final fraction = value.target;
    final rest = value.remaining;
    return Semantics(
      label: [value.name, value.value, ?rest].join(', '),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _header(colors),
          if (fraction != null) ...[
            const SizedBox(height: 6),
            GainerScale(
              progress: value.exceeded
                  ? math.max(fraction, 1.001)
                  : fraction.clamp(0.0, 1.0),
              emphasis: GainerScaleEmphasis.macro,
              fill: macro.colorIn(colors),
              semanticsLabel: '',
            ),
          ],
          if (rest != null) ...[
            const SizedBox(height: GainerSpacing.xxs),
            _rest(colors, rest),
          ],
        ],
      ),
    );
  }

  Widget _header(GainerColors colors) {
    final name = _name(colors);
    final figure = Text(
      value.value,
      style: valueStyle.copyWith(color: colors.primaryText),
    );
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [name, figure],
      );
    }
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: GainerSpacing.xs,
      children: [name, figure],
    );
  }

  /// Farbmarke und Name.
  Widget _name(GainerColors colors) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      GainerMacroDot(macro),
      const SizedBox(width: GainerMacroDot.gap),
      Flexible(
        child: Text(
          value.name,
          style: nameStyle.copyWith(color: colors.secondaryText),
        ),
      ),
    ],
  );

  Widget _rest(GainerColors colors, String rest) {
    if (value.exceeded) {
      return GainerWarningText(rest, style: GainerTypography.footnote);
    }
    final lead = macro == GainerMacro.protein && rest != goalReached;
    return Text(
      rest,
      style: GainerTypography.footnote.copyWith(
        fontWeight: lead ? FontWeight.w600 : FontWeight.w500,
        color: lead ? colors.primaryText : colors.secondaryText,
      ),
    );
  }
}
