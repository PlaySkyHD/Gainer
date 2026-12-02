import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../theme.dart';
import 'gainer_error_text.dart';
import 'gainer_readout.dart';
import 'gainer_scale.dart';

/// Ein Makro der Zusammenfassung: Name, Wert „105 / 165 g“ und darunter eine
/// Nebenskala zum Ziel. Makros sind einfarbig (Spec 3.4).
@immutable
class GainerMacroValue {
  const GainerMacroValue({
    required this.name,
    required this.value,
    this.color,
    this.target,
    this.exceeded = false,
    this.remaining,
  });

  final String name;

  /// Veraltet (Graphit): entfällt in Paket Z. Makros sind einfarbig; der Wert
  /// wird ignoriert.
  final Color? color;

  /// Fertig formatierter Wert, etwa „105 / 165 g“ oder „105 g“.
  final String value;

  /// Anteil am Ziel; über 1 heißt über dem Ziel. Ohne Ziel entfällt die
  /// Skala.
  final double? target;
  final bool exceeded;

  /// Kurzer Rest unter der Skala, etwa „noch 60 g“ oder „12 g über Ziel“.
  final String? remaining;
}

/// Ernährung eines Tages in einer Form für Übersicht und Essen (Spec 6.1):
///
/// - links die übrigen Kalorien als Anzeige „1.136 kcal“ mit „übrig“
///   darunter, rechts „1.264 kcal gegessen“ und „2.400 kcal Ziel“
/// - darunter die Leitskala mit „0 … 2.400 Ziel“
/// - nach einer Haarlinie Protein, Kohlenhydrate und Fett einfarbig mit
///   Wert, Nebenskala und Rest; ab Textgröße 1,15 oder wenn die Spalten
///   nicht reichen als Zeilen
///
/// Über dem Ziel steht die Leitzahl in Warnfarbe mit „über Ziel“ und
/// Warnsymbol. Ohne Ziel zeigt sie nur die gegessene Menge, ohne Skala.
class GainerNutritionSummary extends StatelessWidget {
  const GainerNutritionSummary({
    required this.eaten,
    required this.macros,
    this.target,
    this.remaining,
    this.exceeded = false,
    this.progress = 0,
    this.secondary,
    this.ringDiameter = 116,
    this.ringKey,
    this.centreKey,
    this.compact = false,
    super.key,
  });

  /// Veraltet (Graphit): entfällt in Paket Z. Übersicht und Essen zeigen
  /// dieselbe Form; der Wert wird ignoriert.
  final bool compact;

  /// Formatierte Zahlen ohne Einheit, etwa „1.264“.
  final String eaten;
  final String? target;

  /// Übrig oder überschritten, formatiert; nur mit Ziel.
  final String? remaining;
  final bool exceeded;

  /// Anteil gegessen am Ziel.
  final double progress;
  final List<GainerMacroValue> macros;

  /// Nebenzeile, etwa „Ballaststoffe nicht erfasst · Salz 2,1 / 6 g“.
  final String? secondary;

  /// Veraltet (Graphit): entfällt in Paket Z. Es gibt keinen Ring mehr; der
  /// Wert wird ignoriert.
  final double ringDiameter;

  /// Schlüssel der Leitskala (früher des Rings).
  final Key? ringKey;

  /// Schlüssel der Leitzahl (`GainerReadout`).
  final Key? centreKey;

  /// Ab dieser Textgröße stehen die Makros als Zeilen untereinander.
  static const macroRowsFrom = 1.15;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final goal = target;
    final rest = remaining;
    final hasTarget = goal != null && rest != null;
    final macros = this.macros;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (hasTarget) ...[
          // Leitzahl links, gegessen und Ziel rechts; reicht die Breite nicht,
          // rücken sie darunter.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: GainerSpacing.m,
            runSpacing: GainerSpacing.s,
            children: [
              _Lead(
                valueKey: centreKey,
                value: rest,
                word: exceeded ? 'über Ziel' : 'übrig',
                warning: exceeded,
                colors: colors,
              ),
              _Totals(eaten: eaten, target: goal, colors: colors),
            ],
          ),
          const SizedBox(height: GainerSpacing.s),
          GainerScale(
            key: ringKey,
            // Über dem Ziel zeigt die Skala Warnfüllung und Kerbe.
            progress: exceeded
                ? math.max(progress, 1.001)
                : progress.clamp(0.0, 1.0),
            endLabel: '$goal Ziel',
            semanticsLabel: '$eaten von $goal Kilokalorien',
          ),
        ] else
          _Lead(
            valueKey: centreKey,
            value: eaten,
            word: 'gegessen',
            warning: false,
            colors: colors,
          ),
        if (macros.isNotEmpty) ...[
          const SizedBox(height: GainerSpacing.s),
          // Einzige Linie im Panel: zwischen Leitwert und Makros.
          SizedBox(
            height: 1 / MediaQuery.devicePixelRatioOf(context),
            child: ColoredBox(color: colors.separator),
          ),
          const SizedBox(height: GainerSpacing.s),
          _Macros(macros: macros, colors: colors),
        ],
        if (secondary case final text?) ...[
          const SizedBox(height: GainerSpacing.s),
          Text(
            text,
            style: GainerTypography.footnote.copyWith(
              color: colors.secondaryText,
            ),
          ),
        ],
      ],
    );
  }
}

/// Leitzahl mit Einheit „kcal“ und dem Wort darunter („übrig“, „über Ziel“,
/// „gegessen“). VoiceOver liest beides als ein Element.
class _Lead extends StatelessWidget {
  const _Lead({
    required this.value,
    required this.word,
    required this.warning,
    required this.colors,
    this.valueKey,
  });

  final String value;
  final String word;
  final bool warning;
  final GainerColors colors;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$value Kilokalorien $word',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          GainerReadout(
            key: valueKey,
            value: value,
            unit: 'kcal',
            size: GainerReadoutSize.xl,
            semanticsLabel: '$value Kilokalorien $word',
            color: warning ? colors.warning : null,
          ),
          const SizedBox(height: GainerSpacing.xxs),
          if (warning)
            GainerWarningText(word, style: GainerTypography.footnote)
          else
            Text(
              word,
              style: GainerTypography.footnote.copyWith(
                color: colors.secondaryText,
              ),
            ),
        ],
      ),
    );
  }
}

/// „1.264 kcal gegessen“ und „2.400 kcal Ziel“: Zahl in Mono, Wörter in
/// Geist.
class _Totals extends StatelessWidget {
  const _Totals({
    required this.eaten,
    required this.target,
    required this.colors,
  });

  final String eaten;
  final String target;
  final GainerColors colors;

  @override
  Widget build(BuildContext context) {
    Widget figure(String value, String words) => Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        GainerReadout(
          value: value,
          size: GainerReadoutSize.s,
          semanticsLabel: value,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            words,
            style: GainerTypography.footnote.copyWith(
              color: colors.secondaryText,
            ),
          ),
        ),
      ],
    );
    return Semantics(
      label: '$eaten Kilokalorien gegessen, Ziel $target Kilokalorien',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          figure(eaten, 'kcal gegessen'),
          const SizedBox(height: GainerSpacing.xxs),
          figure(target, 'kcal Ziel'),
        ],
      ),
    );
  }
}

/// Makros in drei Spalten; ab [GainerNutritionSummary.macroRowsFrom] oder
/// wenn ein Text nicht in seine Spalte passt als Zeilen.
class _Macros extends StatelessWidget {
  const _Macros({required this.macros, required this.colors});

  final List<GainerMacroValue> macros;
  final GainerColors colors;

  static const _gap = GainerSpacing.s;

  /// Größe des Warnsymbols vor dem Rest (wie in `GainerWarningText`).
  static final _restGlyph = (GainerTypography.footnote.fontSize ?? 13) + 3;

  bool _columnsFit(BuildContext context, double width) {
    final scaler = MediaQuery.textScalerOf(context);
    if (scaler.scale(1) >= GainerNutritionSummary.macroRowsFrom) return false;
    final column = (width - _gap * (macros.length - 1)) / macros.length;
    final direction = Directionality.of(context);
    bool fits(String text, TextStyle style, {double extra = 0}) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final width = painter.width + extra;
      painter.dispose();
      return width <= column;
    }

    for (final macro in macros) {
      if (!fits(macro.name, _nameStyle) || !fits(macro.value, _valueStyle)) {
        return false;
      }
      // Der Rest darf zwischen Wörtern umbrechen („12 g über / Ziel“), aber
      // kein Wort darf zerbrechen; vor ihm steht ggf. das Warnsymbol.
      final extra = macro.exceeded
          ? GainerDesign.glyph(context, _restGlyph) + GainerSpacing.xs
          : 0.0;
      for (final word in (macro.remaining ?? '').split(' ')) {
        if (!fits(word, GainerTypography.footnote, extra: extra)) {
          return false;
        }
      }
    }
    return true;
  }

  TextStyle get _nameStyle => GainerTypography.label;

  TextStyle get _valueStyle =>
      GainerTypography.value.copyWith(fontWeight: FontWeight.w600);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (_columnsFit(context, constraints.maxWidth)) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (index, macro) in macros.indexed) ...[
                if (index > 0) const SizedBox(width: _gap),
                Expanded(child: _macro(macro, rows: false)),
              ],
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (index, macro) in macros.indexed) ...[
              if (index > 0) const SizedBox(height: GainerSpacing.s),
              _macro(macro, rows: true),
            ],
          ],
        );
      },
    );
  }

  Widget _macro(GainerMacroValue macro, {required bool rows}) {
    final name = Text(
      macro.name,
      style: _nameStyle.copyWith(color: colors.secondaryText),
    );
    final value = Text(
      macro.value,
      style: _valueStyle.copyWith(color: colors.primaryText),
    );
    final fraction = macro.target;
    final rest = macro.remaining;
    return Semantics(
      label: [macro.name, macro.value, ?rest].join(', '),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (rows)
            // Name links, Wert rechts; zu breit rückt der Wert darunter.
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: GainerSpacing.xs,
              children: [name, value],
            )
          else ...[
            name,
            const SizedBox(height: 2),
            value,
          ],
          if (fraction != null) ...[
            const SizedBox(height: 6),
            GainerScale(
              progress: macro.exceeded
                  ? math.max(fraction, 1.001)
                  : fraction.clamp(0.0, 1.0),
              emphasis: GainerScaleEmphasis.secondary,
              semanticsLabel: '',
            ),
          ],
          if (rest != null) ...[
            const SizedBox(height: GainerSpacing.xxs),
            if (macro.exceeded)
              GainerWarningText(rest, style: GainerTypography.footnote)
            else
              Text(
                rest,
                style: GainerTypography.footnote.copyWith(
                  color: colors.secondaryText,
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// Veraltet (Graphit): entfällt in Paket Z. Ersatz: [GainerNutritionSummary]
/// oder `GainerReadout` mit `GainerScale`.
///
/// Zeigt statt des Rings die Zahl als Anzeige, die Beschriftung darunter und
/// eine Leitskala, so breit wie [diameter].
class GainerCalorieRing extends StatelessWidget {
  const GainerCalorieRing({
    required this.progress,
    required this.exceeded,
    required this.value,
    required this.label,
    this.diameter = 116,
    this.centreKey,
    super.key,
  });

  final double progress;
  final bool exceeded;
  final String value;
  final String label;

  /// Breite der Anzeige.
  final double diameter;
  final Key? centreKey;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Semantics(
      label: '$value $label',
      excludeSemantics: true,
      child: SizedBox(
        width: diameter,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            GainerReadout(
              key: centreKey,
              value: value,
              size: GainerReadoutSize.xl,
              semanticsLabel: '$value $label',
              color: exceeded ? colors.warning : null,
            ),
            const SizedBox(height: GainerSpacing.xxs),
            Text(
              label,
              style: GainerTypography.footnote.copyWith(
                color: exceeded ? colors.warning : colors.secondaryText,
              ),
            ),
            const SizedBox(height: GainerSpacing.xs),
            GainerScale(
              progress: exceeded
                  ? math.max(progress, 1.001)
                  : progress.clamp(0.0, 1.0),
              semanticsLabel: '',
            ),
          ],
        ),
      ),
    );
  }
}
