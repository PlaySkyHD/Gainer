import 'dart:math' as math;

import 'package:flutter/cupertino.dart';

import '../theme.dart';
import 'gainer_progress_bar.dart';

/// Ein Makro der Zusammenfassung: Name mit Farbpunkt, Wert „105 / 165 g“
/// und darunter ein schmaler Balken zum Ziel.
@immutable
class GainerMacroValue {
  const GainerMacroValue({
    required this.name,
    required this.color,
    required this.value,
    this.target,
    this.exceeded = false,
    this.remaining,
  });

  final String name;
  final Color color;

  /// Fertig formatierter Wert, etwa „105 / 165 g“ oder „105 g“.
  final String value;

  /// Anteil am Ziel (0 bis 1); ohne Ziel entfällt der Balken.
  final double? target;
  final bool exceeded;

  /// Kurzer Rest unter dem Balken, etwa „noch 60 g“ oder „12 g über Ziel“.
  final String? remaining;
}

/// Ernährung eines Tages in einer Form für Übersicht und Essen: Ring mit
/// übrigen Kalorien links, gegessen und Ziel rechts, darunter Protein,
/// Kohlenhydrate und Fett und eine Nebenzeile. Ohne Ziel gibt es keinen
/// Ring, nur die gegessene Menge.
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

  /// Für den schnellen Blick in der Übersicht: Ring mit übrigen Kalorien,
  /// daneben je Makro nur der Rest („noch 60 g“) mit Balken, gegessen und
  /// Ziel als eine Zeile unter dem Ring, ohne Nebenzeile.
  final bool compact;

  /// Formatierte Zahlen ohne Einheit, etwa „1.264“.
  final String eaten;
  final String? target;

  /// Übrig oder überschritten, formatiert; nur mit Ziel.
  final String? remaining;
  final bool exceeded;

  /// Anteil gegessen am Ziel, 0 bis 1.
  final double progress;
  final List<GainerMacroValue> macros;

  /// Nebenzeile, etwa „Ballaststoffe nicht erfasst · Salz 2,1 / 6 g“.
  final String? secondary;
  final double ringDiameter;
  final Key? ringKey;
  final Key? centreKey;

  @override
  Widget build(BuildContext context) {
    if (compact) return _compact(context);
    final colors = GainerDesign.colorsOf(context);
    final hasTarget = target != null && remaining != null;
    final figures = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _Figure(value: eaten, label: 'kcal gegessen', colors: colors),
        if (hasTarget) ...[
          const SizedBox(height: GainerSpacing.s),
          _Figure(value: target!, label: 'kcal Ziel', colors: colors),
        ],
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (hasTarget)
          Row(
            children: [
              GainerCalorieRing(
                key: ringKey,
                centreKey: centreKey,
                progress: progress,
                exceeded: exceeded,
                value: remaining!,
                label: exceeded ? 'kcal zu viel' : 'kcal übrig',
                diameter: ringDiameter,
              ),
              const SizedBox(width: GainerSpacing.l),
              Expanded(child: figures),
            ],
          )
        else
          // Ohne Ziel sagt ein Ring nichts; die Menge steht als Zahl da.
          figures,
        if (macros.isNotEmpty) ...[
          const SizedBox(height: GainerSpacing.m),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (index, macro) in macros.indexed) ...[
                if (index > 0) const SizedBox(width: GainerSpacing.s),
                Expanded(
                  child: _Macro(macro: macro, colors: colors),
                ),
              ],
            ],
          ),
        ],
        if (secondary case final text?) ...[
          const SizedBox(height: GainerSpacing.s),
          Text(
            text,
            style: GainerTypography.label.copyWith(color: colors.secondaryText),
          ),
        ],
      ],
    );
  }

  Widget _compact(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final hasTarget = target != null && remaining != null;
    // Ab großer Schrift stehen die Makros unter dem Ring, sonst daneben.
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.35;
    final sideBySide = !large && MediaQuery.sizeOf(context).width >= 340;
    final totals = Text(
      hasTarget ? '$eaten / $target kcal' : '$eaten kcal gegessen',
      textAlign: hasTarget && !large ? TextAlign.center : TextAlign.start,
      style: GainerTypography.label.copyWith(
        color: colors.secondaryText,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    final lead = hasTarget
        ? Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              GainerCalorieRing(
                key: ringKey,
                centreKey: centreKey,
                progress: progress,
                exceeded: exceeded,
                value: remaining!,
                label: exceeded ? 'kcal zu viel' : 'kcal übrig',
                diameter: ringDiameter,
              ),
              const SizedBox(height: GainerSpacing.xxs),
              // So breit wie der Ring; bei großer Schrift bricht die Zeile
              // um, statt die Makros daneben zu verdrängen.
              SizedBox(
                width: ringDiameter + GainerSpacing.l,
                child: Semantics(
                  label: '$eaten von $target kcal gegessen',
                  excludeSemantics: true,
                  child: totals,
                ),
              ),
            ],
          )
        : _Figure(value: eaten, label: 'kcal gegessen', colors: colors);
    final macroList = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (index, macro) in macros.indexed) ...[
          if (index > 0) const SizedBox(height: GainerSpacing.s),
          _CompactMacro(macro: macro, colors: colors),
        ],
      ],
    );
    // Bei großer Schrift ersetzt eine Zahl den Ring: So stehen übrige
    // Kalorien und Protein ohne Scrollen untereinander.
    final Widget first = large && hasTarget
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _Figure(
                valueKey: centreKey,
                value: remaining!,
                label: exceeded ? 'kcal zu viel' : 'kcal übrig',
                colors: colors,
                valueColor: exceeded ? colors.warning : null,
              ),
              Semantics(
                label: '$eaten von $target kcal gegessen',
                excludeSemantics: true,
                child: totals,
              ),
            ],
          )
        : lead;
    if (!sideBySide || macros.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Align(alignment: Alignment.centerLeft, child: first),
          if (macros.isNotEmpty) ...[
            const SizedBox(height: GainerSpacing.m),
            macroList,
          ],
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        lead,
        const SizedBox(width: GainerSpacing.l),
        Expanded(child: macroList),
      ],
    );
  }
}

/// Makro in der kompakten Form: Name klein, darunter der Rest („noch 60 g“)
/// oder ohne Ziel der Wert und der Balken; so passt es auch schmal und groß.
class _CompactMacro extends StatelessWidget {
  const _CompactMacro({required this.macro, required this.colors});

  final GainerMacroValue macro;
  final GainerColors colors;

  @override
  Widget build(BuildContext context) {
    final fraction = macro.target;
    return Semantics(
      label: [macro.name, macro.value, ?macro.remaining].join(', '),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: macro.color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: GainerSpacing.xxs),
              Flexible(
                child: Text(
                  macro.name,
                  style: GainerTypography.label.copyWith(
                    color: colors.secondaryText,
                  ),
                ),
              ),
            ],
          ),
          Text(
            macro.remaining ?? macro.value,
            style: GainerTypography.body.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: colors.primaryText,
            ),
          ),
          if (fraction != null) ...[
            const SizedBox(height: GainerSpacing.xxs),
            GainerProgressBar(
              consumed: fraction,
              target: 1,
              height: 4,
              warnWhenExceeded: false,
              color: macro.exceeded ? colors.warning : macro.color,
            ),
          ],
        ],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({
    required this.value,
    required this.label,
    required this.colors,
    this.valueColor,
    this.valueKey,
  });

  final String value;
  final String label;
  final GainerColors colors;
  final Color? valueColor;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$value $label',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            key: valueKey,
            style: GainerTypography.title.copyWith(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: valueColor ?? colors.primaryText,
            ),
          ),
          Text(
            label,
            style: GainerTypography.label.copyWith(color: colors.secondaryText),
          ),
        ],
      ),
    );
  }
}

class _Macro extends StatelessWidget {
  const _Macro({required this.macro, required this.colors});

  final GainerMacroValue macro;
  final GainerColors colors;

  @override
  Widget build(BuildContext context) {
    final fraction = macro.target;
    return Semantics(
      label: [macro.name, macro.value, ?macro.remaining].join(' '),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: macro.color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: GainerSpacing.xxs),
              Flexible(
                child: Text(
                  macro.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GainerTypography.caption.copyWith(
                    fontWeight: FontWeight.w600,
                    color: colors.secondaryText,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            macro.value,
            style: GainerTypography.body.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: colors.primaryText,
            ),
          ),
          if (fraction != null) ...[
            const SizedBox(height: GainerSpacing.xxs),
            GainerProgressBar(
              consumed: fraction,
              target: 1,
              height: 4,
              warnWhenExceeded: false,
              color: macro.exceeded ? colors.warning : macro.color,
            ),
          ],
          if (macro.remaining case final text?) ...[
            const SizedBox(height: 2),
            Text(
              text,
              // Die Warnung trägt der Balken; der Text bleibt ruhig.
              style: GainerTypography.caption.copyWith(
                color: colors.secondaryText,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Offener Ring (270°, Lücke unten) mit übrigen Kalorien in der Mitte.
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

  static const _stroke = 9.0;

  final double progress;
  final bool exceeded;
  final String value;
  final String label;
  final double diameter;
  final Key? centreKey;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Semantics(
      label: '$value $label',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: diameter,
        child: CustomPaint(
          painter: _RingPainter(
            progress: progress.clamp(0, 1).toDouble(),
            track: colors.elevatedSurface,
            fill: exceeded ? colors.warning : colors.accent,
            stroke: _stroke,
          ),
          child: Padding(
            padding: const EdgeInsets.all(_stroke + GainerSpacing.s),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    value,
                    key: centreKey,
                    maxLines: 1,
                    style: GainerTypography.title.copyWith(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: colors.primaryText,
                    ),
                  ),
                  Text(
                    label,
                    maxLines: 1,
                    style: GainerTypography.caption.copyWith(
                      color: exceeded ? colors.warning : colors.secondaryText,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.progress,
    required this.track,
    required this.fill,
    required this.stroke,
  });

  static const _start = math.pi * 3 / 4;
  static const _sweep = math.pi * 3 / 2;

  final double progress;
  final Color track;
  final Color fill;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = (math.min(size.width, size.height) - stroke) / 2;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: radius,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, _start, _sweep, false, paint..color = track);
    if (progress > 0) {
      canvas.drawArc(
        rect,
        _start,
        _sweep * progress,
        false,
        paint..color = fill,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress ||
      old.track != track ||
      old.fill != fill ||
      old.stroke != stroke;
}
