import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../theme.dart';
import 'gainer_calorie_arc.dart';
import 'gainer_error_text.dart';
import 'gainer_macro_bar.dart';
import 'gainer_readout.dart';
import 'gainer_scale.dart';

export 'gainer_macro_bar.dart' show GainerMacro, GainerMacroValue;

/// Ernährung eines Tages in einer Form für Übersicht, Essen und Kalender
/// (Spec 6.1, R5 D.1, D.2):
///
/// - mit Ziel der Kalorienbogen mit der übrigen Menge „1.136“ und
///   „kcal übrig“ in der Mitte; rechts „1.264 gegessen“ und „2.400 Ziel“,
///   wenn die Breite reicht, sonst darunter in einer Zeile
/// - ab Textgröße [arcUntil] oder mit mehr als fünf Zeichen in der Mitte
///   das frühere Layout: Leitzahl mit „übrig“, rechts gegessen und Ziel,
///   darunter die Leitskala „0 … 2.400 Ziel“
/// - nach einer Haarlinie Protein, Kohlenhydrate und Fett als farbige
///   Makrobalken (`GainerMacroBar`); ab Textgröße [macroRowsFrom] oder wenn
///   die Spalten nicht reichen als Zeilen
///
/// Über dem Ziel steht die Mitte in Warnfarbe mit „über Ziel“ und
/// Warnsymbol. Ohne Ziel zeigt sie nur die gegessene Menge, ohne Grafik.
///
/// [compact] (Übersicht, Council R4 N5): Bis Textgröße [compactArcUntil]
/// steht der kompakte Bogen (28 pt niedriger), und die Haarlinie vor den
/// Makros hat oben und unten 8 statt 12 pt Abstand, damit der Protein-Rest
/// im ersten Bildschirm über der Tableiste steht. Der Essen-Tab zeigt den
/// großen Bogen.
class GainerNutritionSummary extends StatelessWidget {
  const GainerNutritionSummary({
    required this.eaten,
    required this.macros,
    this.target,
    this.remaining,
    this.exceeded = false,
    this.progress = 0,
    this.secondary,
    this.targetNote,
    this.ringKey,
    this.centreKey,
    this.compact = false,
    super.key,
  });

  /// Formatierte Zahlen ohne Einheit, etwa „1.264“.
  final String eaten;
  final String? target;

  /// Übrig oder überschritten, formatiert; nur mit Ziel.
  final String? remaining;
  final bool exceeded;

  /// Anteil gegessen am Ziel.
  final double progress;

  /// Makros; ohne `macro` gilt die Position (Protein, Kohlenhydrate, Fett).
  final List<GainerMacroValue> macros;

  /// Nebenzeile, etwa „Ballaststoffe nicht erfasst · Salz 2,1 / 6 g“.
  final String? secondary;

  /// Kleiner Zusatz unter den Kalorien, der das Ziel erklärt, etwa
  /// „inkl. +390 Aktivität“; nur mit Ziel. Die Semantik trägt der Aufrufer.
  final String? targetNote;

  /// Schlüssel der Grafik: Kalorienbogen bzw. im Rückfall Leitskala.
  final Key? ringKey;

  /// Schlüssel der Leitzahl (`GainerReadout`).
  final Key? centreKey;

  /// Kompakte Form für die Übersicht.
  final bool compact;

  /// Ab dieser Textgröße stehen die Makros als Zeilen untereinander.
  static const macroRowsFrom = 1.15;

  /// Ab dieser Textgröße zeigt die Zusammenfassung statt des Bogens die
  /// Leitskala.
  static const arcUntil = 1.3;

  /// Höchstens so viele Zeichen passen in die Mitte des Bogens (9.999).
  static const arcCentreChars = 5;

  /// Bis unter diese Textgröße passt die Mitte („9.999“ in `readoutL`) mit
  /// 4 pt Luft in den kompakten Bogen; darüber steht der große.
  static const compactArcUntil = 1.1;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final macros = this.macros;
    final gap = compact ? GainerSpacing.xs : GainerSpacing.s;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _calories(context),
        if (targetNote case final note? when target != null)
          ExcludeSemantics(
            child: Text(
              note,
              key: const ValueKey('gainer-nutrition-target-note'),
              textAlign: TextAlign.end,
              style: GainerTypography.footnote.copyWith(
                color: colors.secondaryText,
              ),
            ),
          ),
        if (macros.isNotEmpty) ...[
          SizedBox(height: gap),
          // Einzige Linie im Panel: zwischen Leitwert und Makros.
          SizedBox(
            height: 1 / MediaQuery.devicePixelRatioOf(context),
            child: ColoredBox(color: colors.separator),
          ),
          SizedBox(height: gap),
          _Macros(macros: macros),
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

  /// Kalorien: Bogen, Rückfall auf die Skala oder ohne Ziel die gegessene
  /// Menge.
  Widget _calories(BuildContext context) {
    final goal = target;
    final rest = remaining;
    if (goal == null || rest == null) {
      return _Lead(
        valueKey: centreKey,
        value: eaten,
        word: 'gegessen',
        warning: false,
      );
    }
    final scale = MediaQuery.textScalerOf(context).scale(1);
    if (scale < arcUntil && rest.length <= arcCentreChars) {
      return _ArcSummary(
        summary: this,
        target: goal,
        rest: rest,
        geometry: compact && scale < compactArcUntil
            ? GainerCalorieArcGeometry.compact
            : GainerCalorieArcGeometry.regular,
      );
    }
    return _ScaleSummary(
      eaten: eaten,
      target: goal,
      rest: rest,
      exceeded: exceeded,
      progress: progress,
      ringKey: ringKey,
      centreKey: centreKey,
    );
  }
}

/// Wort unter der Leitzahl: übrig oder über dem Ziel.
String _restWord({required bool exceeded}) => exceeded ? 'über Ziel' : 'übrig';

/// Semantik der Mitte, unverändert zum früheren Layout.
String _restLabel(String rest, {required bool exceeded}) =>
    '$rest Kilokalorien ${_restWord(exceeded: exceeded)}';

/// Semantik der Summen.
String _totalsLabel(String eaten, String target) =>
    '$eaten Kilokalorien gegessen, Ziel $target Kilokalorien';

/// Semantik der Grafik.
String _graphicLabel(String eaten, String target) =>
    '$eaten von $target Kilokalorien';

/// Kalorienbogen mit Mitte und Summen (R5 D.1). Die Summen stehen rechts,
/// wenn `Bogenbreite + 16 + Summenbreite` passt, sonst mittig unter dem
/// Bogen in einer Zeile.
class _ArcSummary extends StatelessWidget {
  const _ArcSummary({
    required this.summary,
    required this.target,
    required this.rest,
    required this.geometry,
  });

  /// Gegessen, Anteil, Überschreitung und Schlüssel.
  final GainerNutritionSummary summary;
  final String target;
  final String rest;
  final GainerCalorieArcGeometry geometry;

  static const _gap = GainerSpacing.m;

  @override
  Widget build(BuildContext context) {
    final eaten = summary.eaten;
    final exceeded = summary.exceeded;
    final progress = summary.progress;
    final arc = SizedBox.fromSize(
      size: geometry.size,
      child: Stack(
        children: [
          GainerCalorieArc(
            key: summary.ringKey,
            geometry: geometry,
            // Über dem Ziel zeigt der Bogen Warnfüllung und Kerbe.
            progress: exceeded
                ? math.max(progress, 1.001)
                : progress.clamp(0.0, 1.0),
            semanticsLabel: _graphicLabel(eaten, target),
          ),
          Positioned.fill(
            child: _ArcCentre(
              rest: rest,
              exceeded: exceeded,
              valueKey: summary.centreKey,
              geometry: geometry,
            ),
          ),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final needed =
            geometry.size.width +
            _gap +
            _ArcTotals.width(context, eaten, target);
        if (constraints.maxWidth >= needed) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              arc,
              const SizedBox(width: _gap),
              Expanded(
                child: SizedBox(
                  height: geometry.size.height,
                  child: CustomSingleChildLayout(
                    delegate: _CentreOnArc(geometry.centre.dy),
                    child: _ArcTotals(eaten: eaten, target: target),
                  ),
                ),
              ),
            ],
          );
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            arc,
            const SizedBox(height: GainerSpacing.xs),
            _ArcTotalsLine(eaten: eaten, target: target),
          ],
        );
      },
    );
  }
}

/// Setzt die Summen senkrecht mittig zu `M` des Bogens.
class _CentreOnArc extends SingleChildLayoutDelegate {
  const _CentreOnArc(this.centreY);

  /// Höhe von `M` in der Box des Bogens.
  final double centreY;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final top = centreY - childSize.height / 2;
    return Offset(
      0,
      top.clamp(0.0, math.max(0.0, size.height - childSize.height)),
    );
  }

  @override
  bool shouldRelayout(_CentreOnArc oldDelegate) =>
      oldDelegate.centreY != centreY;
}

/// Mitte des Bogens: Leitzahl in `readoutL` ohne Einheit, ihre Mitte 8 pt
/// über `M`, 4 pt darunter „kcal übrig“ bzw. über dem Ziel die Zahl in
/// Warnfarbe und „über Ziel“ mit Warnsymbol. VoiceOver liest beides als ein
/// Element.
class _ArcCentre extends StatelessWidget {
  const _ArcCentre({
    required this.rest,
    required this.exceeded,
    required this.valueKey,
    required this.geometry,
  });

  final String rest;
  final bool exceeded;
  final Key? valueKey;
  final GainerCalorieArcGeometry geometry;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final label = _restLabel(rest, exceeded: exceeded);
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: CustomMultiChildLayout(
        delegate: _ArcCentreLayout(geometry),
        children: [
          LayoutId(
            id: _ArcCentreLayout.number,
            child: GainerReadout(
              key: valueKey,
              value: rest,
              size: GainerReadoutSize.l,
              semanticsLabel: label,
              color: exceeded ? colors.warning : null,
            ),
          ),
          LayoutId(
            id: _ArcCentreLayout.word,
            child: exceeded
                ? GainerWarningText(
                    _restWord(exceeded: true),
                    style: GainerTypography.footnote,
                  )
                : Text(
                    'kcal übrig',
                    textAlign: TextAlign.center,
                    style: GainerTypography.footnote.copyWith(
                      color: colors.secondaryText,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Lage von Zahl und Wort in der Mitte des Bogens.
class _ArcCentreLayout extends MultiChildLayoutDelegate {
  _ArcCentreLayout(this.geometry);

  final GainerCalorieArcGeometry geometry;

  static const number = 'number';
  static const word = 'word';

  /// Mitte der Zahl über `M`.
  static const _lift = 8.0;

  /// Abstand zwischen Zahl und Wort.
  static const _gap = GainerSpacing.xxs;

  @override
  void performLayout(Size size) {
    final loose = BoxConstraints.loose(Size.square(geometry.innerRadius * 2));
    final numberSize = layoutChild(number, loose);
    final wordSize = layoutChild(word, loose);
    final centre = geometry.centre;
    final numberTop = centre.dy - _lift - numberSize.height / 2;
    positionChild(number, Offset(centre.dx - numberSize.width / 2, numberTop));
    positionChild(
      word,
      Offset(
        centre.dx - wordSize.width / 2,
        numberTop + numberSize.height + _gap,
      ),
    );
  }

  @override
  bool shouldRelayout(_ArcCentreLayout oldDelegate) =>
      oldDelegate.geometry != geometry;
}

/// Summen rechts vom Bogen: „1.264 gegessen“ und „2.400 Ziel“, Zahlen in
/// `readoutS`, alles in Sekundärtext.
class _ArcTotals extends StatelessWidget {
  const _ArcTotals({required this.eaten, required this.target});

  final String eaten;
  final String target;

  static const _eatenWord = 'gegessen';
  static const _targetWord = 'Ziel';

  /// Abstand zwischen Zahl und Wort.
  static const _wordGap = 6.0;

  /// Gemessene Breite der Summen mit der aktuellen Textgröße.
  static double width(BuildContext context, String eaten, String target) {
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    double measure(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    const number = GainerTypography.readoutS;
    const word = GainerTypography.footnote;
    return math.max(
      measure(eaten, number) + _wordGap + measure(_eatenWord, word),
      measure(target, number) + _wordGap + measure(_targetWord, word),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: _totalsLabel(eaten, target),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _Figure(value: eaten, words: _eatenWord, quiet: true),
          const SizedBox(height: GainerSpacing.xxs),
          _Figure(value: target, words: _targetWord, quiet: true),
        ],
      ),
    );
  }
}

/// Summen unter dem Bogen in einer Zeile: „1.264 gegessen · 2.400 Ziel“.
class _ArcTotalsLine extends StatelessWidget {
  const _ArcTotalsLine({required this.eaten, required this.target});

  final String eaten;
  final String target;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Semantics(
      label: _totalsLabel(eaten, target),
      excludeSemantics: true,
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: GainerSpacing.xs,
        children: [
          _Figure(value: eaten, words: _ArcTotals._eatenWord, quiet: true),
          Text(
            '·',
            style: GainerTypography.footnote.copyWith(
              color: colors.secondaryText,
            ),
          ),
          _Figure(value: target, words: _ArcTotals._targetWord, quiet: true),
        ],
      ),
    );
  }
}

/// Rückfall ab Textgröße 1,3 (heutiges Layout): Leitzahl mit Einheit und
/// „übrig“, rechts gegessen und Ziel, darunter die Leitskala.
class _ScaleSummary extends StatelessWidget {
  const _ScaleSummary({
    required this.eaten,
    required this.target,
    required this.rest,
    required this.exceeded,
    required this.progress,
    required this.ringKey,
    required this.centreKey,
  });

  final String eaten;
  final String target;
  final String rest;
  final bool exceeded;
  final double progress;
  final Key? ringKey;
  final Key? centreKey;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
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
              word: _restWord(exceeded: exceeded),
              warning: exceeded,
            ),
            _Totals(eaten: eaten, target: target),
          ],
        ),
        const SizedBox(height: GainerSpacing.s),
        // Einfarbig: Der Verlauf gilt nur für Bogen und Pausenbalken.
        GainerScale(
          key: ringKey,
          // Über dem Ziel zeigt die Skala Warnfüllung und Kerbe.
          progress: exceeded
              ? math.max(progress, 1.001)
              : progress.clamp(0.0, 1.0),
          endLabel: '$target Ziel',
          semanticsLabel: _graphicLabel(eaten, target),
        ),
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
    this.valueKey,
  });

  final String value;
  final String word;
  final bool warning;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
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
  const _Totals({required this.eaten, required this.target});

  final String eaten;
  final String target;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: _totalsLabel(eaten, target),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _Figure(value: eaten, words: 'kcal gegessen'),
          const SizedBox(height: GainerSpacing.xxs),
          _Figure(value: target, words: 'kcal Ziel'),
        ],
      ),
    );
  }
}

/// Zahl in `readoutS` mit Wörtern in `footnote` auf der Grundlinie; mit
/// [quiet] auch die Zahl in Sekundärtext.
class _Figure extends StatelessWidget {
  const _Figure({required this.value, required this.words, this.quiet = false});

  final String value;
  final String words;
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        GainerReadout(
          value: value,
          size: GainerReadoutSize.s,
          semanticsLabel: value,
          color: quiet ? colors.secondaryText : null,
        ),
        const SizedBox(width: _ArcTotals._wordGap),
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
  }
}

/// Makros in drei Spalten; ab [GainerNutritionSummary.macroRowsFrom] oder
/// wenn ein Text nicht in seine Spalte passt als Zeilen. Jedes Makro ist ein
/// [GainerMacroBar]; ohne Angabe gilt die Position. In Spalten steht jeder
/// Wert unter seinem Namen, auch ein kurzer ohne Ziel („105 g“), damit die
/// drei Makros im selben Raster stehen.
class _Macros extends StatelessWidget {
  const _Macros({required this.macros});

  final List<GainerMacroValue> macros;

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
      if (!fits(
            macro.name,
            GainerMacroBar.nameStyle,
            extra: GainerMacroBar.markExtent,
          ) ||
          !fits(macro.value, GainerMacroBar.valueStyle)) {
        return false;
      }
      // Der Rest darf zwischen Wörtern umbrechen („12 g über / Ziel“), aber
      // kein Wort darf zerbrechen; vor ihm steht ggf. das Warnsymbol.
      final extra = macro.exceeded
          ? GainerDesign.glyph(context, _restGlyph) + GainerSpacing.xs
          : 0.0;
      for (final word in (macro.remaining ?? '').split(' ')) {
        if (!fits(
          word,
          GainerTypography.footnote.copyWith(fontWeight: FontWeight.w600),
          extra: extra,
        )) {
          return false;
        }
      }
    }
    return true;
  }

  Widget _bar(int index, GainerMacroValue value, {bool stacked = false}) {
    final macro = value.macro;
    assert(
      macro != null || index < GainerMacro.values.length,
      'Ab dem vierten Makro braucht GainerMacroValue.macro eine Angabe.',
    );
    const last = GainerMacro.fat;
    return GainerMacroBar(
      macro: macro ?? (index < last.index ? GainerMacro.values[index] : last),
      value: value,
      stacked: stacked,
    );
  }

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
                Expanded(child: _bar(index, macro, stacked: true)),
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
              _bar(index, macro),
            ],
          ],
        );
      },
    );
  }
}
