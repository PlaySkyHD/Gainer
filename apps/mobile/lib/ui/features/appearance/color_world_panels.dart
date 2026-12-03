import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'appearance_texts.dart';

/// Farbwelt-Auswahl der Seite „Darstellung“ (Spec 8.3, R5 D.9): ein Panel
/// je Welt aus `GainerColorWorlds.all` (Graphit, Mitternacht, Iris),
/// untereinander. Ein Tipp wählt die Welt
/// sofort, mit Auswahl-Haptik; ein Tipp auf die gewählte Welt tut nichts.
class ColorWorldPanels extends StatelessWidget {
  const ColorWorldPanels({
    required this.selected,
    required this.onChanged,
    super.key,
  });

  final GainerColorWorld selected;
  final ValueChanged<GainerColorWorld> onChanged;

  void _select(GainerColorWorld world) {
    if (identical(world, selected)) return;
    unawaited(GainerHaptics.selection());
    onChanged(world);
  }

  @override
  Widget build(BuildContext context) {
    const worlds = GainerColorWorlds.all;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < worlds.length; i++) ...[
          if (i > 0) const SizedBox(height: GainerSpacing.panelGap),
          ColorWorldPanel(
            key: ValueKey('color-world-${worlds[i].id}'),
            world: worlds[i],
            selected: identical(worlds[i], selected),
            onTap: () => _select(worlds[i]),
          ),
        ],
      ],
    );
  }
}

/// Panel einer Farbwelt, ganz tippbar mit Hervorhebung: links die Vorschau,
/// in der Mitte Name und Kurzbeschreibung, rechts das Auswahlquadrat. Ab
/// Textgröße [stackScale] steht die Vorschau über dem Text.
///
/// Das gewählte Panel trägt seine Kante mit 1,5 pt im Auswahlrahmen
/// `selectionFrame` (R5 D.7, wie Segment und Tableiste; in Graphit und Iris
/// die Textfarbe, in Mitternacht dunkel Mint). VoiceOver
/// liest ein Element, etwa „Mitternacht, Mint auf Blau wie das App-Symbol“,
/// mit „ausgewählt“ in einer exklusiven Gruppe.
class ColorWorldPanel extends StatelessWidget {
  const ColorWorldPanel({
    required this.world,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final GainerColorWorld world;
  final bool selected;
  final VoidCallback onTap;

  /// Ab dieser Textgröße steht die Vorschau über dem Text.
  static const stackScale = 1.3;

  /// Mindesthöhe des Panels.
  static const minHeight = 88.0;

  /// Abstand zwischen Vorschau, Text und Auswahlquadrat.
  static const _gap = GainerSpacing.s;

  static bool _stacked(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(17) >= 17 * stackScale;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final radius = BorderRadius.circular(GainerRadii.panel);
    return Semantics(
      inMutuallyExclusiveGroup: true,
      child: GainerPressable(
        onTap: onTap,
        selected: selected,
        semanticLabel: colorWorldSemanticsLabel(world),
        borderRadius: radius,
        child: DecoratedBox(
          // Über der 1-px-Kante des Panels, ohne es größer zu machen.
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            border: selected
                ? Border.all(color: colors.selectionFrame, width: 1.5)
                : null,
            borderRadius: radius,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: minHeight),
            child: GainerCard(
              child: _stacked(context) ? _stackedContent() : _rowContent(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _rowContent() => Row(
    children: [
      ColorWorldPreview(world: world),
      const SizedBox(width: _gap),
      Expanded(child: _WorldLabel(world)),
      const SizedBox(width: _gap),
      ColorWorldSelectionSquare(selected: selected),
    ],
  );

  Widget _stackedContent() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ColorWorldPreview(world: world),
      const SizedBox(height: _gap),
      Row(
        children: [
          Expanded(child: _WorldLabel(world)),
          const SizedBox(width: _gap),
          ColorWorldSelectionSquare(selected: selected),
        ],
      ),
    ],
  );
}

/// Name in `headline`, darunter die Kurzbeschreibung in `meta`.
class _WorldLabel extends StatelessWidget {
  const _WorldLabel(this.world);

  final GainerColorWorld world;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          world.name,
          style: GainerTypography.headline.copyWith(color: colors.primaryText),
        ),
        const SizedBox(height: 2),
        Text(
          world.summary,
          style: GainerTypography.meta.copyWith(color: colors.secondaryText),
        ),
      ],
    );
  }
}

/// Auswahlquadrat 24 × 24: gewählt als Umkehrung mit Haken, sonst ein
/// 1,5-pt-Rahmen in `control`. Wechselt sofort, ohne Animation (Spec 7).
class ColorWorldSelectionSquare extends StatelessWidget {
  const ColorWorldSelectionSquare({required this.selected, super.key});

  final bool selected;

  static const size = 24.0;

  /// Haken-Radius 8 bei 40 pt, im Maßstab des kleineren Quadrats.
  static const _radius = BorderRadius.all(Radius.circular(6));

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return SizedBox.square(
      dimension: size,
      child: selected
          ? DecoratedBox(
              decoration: BoxDecoration(
                color: colors.accent,
                borderRadius: _radius,
              ),
              child: Center(
                child: GainerGlyphIcon(
                  GainerGlyph.squareCheck,
                  size: 18,
                  color: colors.onAccent,
                ),
              ),
            )
          : DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: _radius,
                border: Border.all(color: colors.control, width: 1.5),
              ),
            ),
    );
  }
}

/// Vorschau einer Farbwelt, 104 × 64 (R5 D.9): links Dunkel, rechts Hell,
/// je unter `GainerDesign.preview` mit den eigenen Flächen der Welt. Jede
/// Hälfte zeigt Signaltaste, Mini-Bogen mit den drei Farbmarken der Makros
/// und erledigtes Haken-Quadrat; in Mitternacht dunkel trägt der Bogen den
/// Verlauf. Kein Glow. Mit „Kontrast erhöhen“ zeigt sie die HC-Paletten.
/// Rein visuell, VoiceOver liest den Namen des Panels.
class ColorWorldPreview extends StatelessWidget {
  const ColorWorldPreview({required this.world, super.key});

  final GainerColorWorld world;

  static const size = Size(104, 64);

  /// Bausteine je Hälfte, für Tests.
  static const keyKey = ValueKey('color-world-preview-key');
  static const arcKey = ValueKey('color-world-preview-arc');
  static const macrosKey = ValueKey('color-world-preview-macros');
  static const checkKey = ValueKey('color-world-preview-check');

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final radius = BorderRadius.circular(GainerRadii.field);
    return ExcludeSemantics(
      child: SizedBox.fromSize(
        size: size,
        child: DecoratedBox(
          // Die Kante grenzt die dunkle Hälfte auch auf dem dunklen Panel ab.
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            border: Border.all(color: colors.edge),
            borderRadius: radius,
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final brightness in const [
                  Brightness.dark,
                  Brightness.light,
                ])
                  Expanded(
                    child: GainerDesign.preview(
                      world: world,
                      brightness: brightness,
                      child: const _PreviewHalf(),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Eine Hälfte der Vorschau auf der Seitenfläche ihrer Palette: oben die
/// Signaltaste, unten links der Mini-Bogen mit den Farbmarken in der Mitte,
/// rechts daneben das Haken-Quadrat unter der offenen Seite des Bogens.
///
/// Taste und Haken stehen im Kleinformat (40 × 20 bzw. 12 × 12), weil die
/// Bausteine selbst eine Trefferfläche von 44 pt haben.
class _PreviewHalf extends StatelessWidget {
  const _PreviewHalf();

  static const _inset = 6.0;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return ColoredBox(
      color: colors.background,
      child: const Padding(
        padding: EdgeInsets.all(_inset),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _MiniKey(key: ColorWorldPreview.keyKey),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                SizedBox.square(
                  key: ColorWorldPreview.arcKey,
                  dimension: ColorWorldMiniArc.diameter,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      ColorWorldMiniArc(),
                      _MiniMacros(key: ColorWorldPreview.macrosKey),
                    ],
                  ),
                ),
                _MiniCheck(key: ColorWorldPreview.checkKey),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Kalorienbogen im Kleinformat (R5 D.9): Durchmesser 28, Band 3, 270°
/// unten offen, zu [progress] gefüllt. Füllung im Signal, bei
/// `style.gradient` mit dem Verlauf `gradientStart` → `signal` wie der echte
/// Bogen; hell und in HC mit Kontur in `signalEdge`. Ohne Zeiger und
/// Teilstriche, die im Kleinformat nur rauschen würden.
class ColorWorldMiniArc extends StatelessWidget {
  const ColorWorldMiniArc({this.progress = 0.6, super.key});

  /// Gefüllter Anteil.
  final double progress;

  static const diameter = 28.0;
  static const band = 3.0;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return GainerSignalSurface(
      kind: GainerSignalKind.progress,
      child: SizedBox.square(
        dimension: diameter,
        child: CustomPaint(
          painter: _MiniArcPainter(
            progress: progress,
            track: colors.track,
            fill: colors.signal,
            gradientStart: colors.style.gradient ? colors.gradientStart : null,
            edge: colors.signalEdge == colors.signal ? null : colors.signalEdge,
          ),
        ),
      ),
    );
  }
}

class _MiniArcPainter extends CustomPainter {
  const _MiniArcPainter({
    required this.progress,
    required this.track,
    required this.fill,
    required this.gradientStart,
    required this.edge,
  });

  final double progress;
  final Color track;
  final Color fill;

  /// Anfang des Verlaufs; null ohne Verlauf.
  final Color? gradientStart;

  /// Kontur der Füllung; null, wo sie unsichtbar wäre (dunkel ohne HC).
  final Color? edge;

  static const _start = GainerCalorieArc.startAngle;
  static const _sweep = GainerCalorieArc.sweepAngle;
  static const _band = ColorWorldMiniArc.band;

  /// Kontur im Kleinformat: dünner als 1 pt, damit vom 3-pt-Band Signal
  /// sichtbar bleibt.
  static const _edgeWidth = 0.75;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = (size.shortestSide - _band) / 2;
    final centre = size.center(Offset.zero);
    final rect = Rect.fromCircle(center: centre, radius: radius);
    canvas.drawArc(rect, _start, _sweep, false, _stroke(track, _band));
    final sweep = _sweep * progress.clamp(0.0, 1.0);
    if (sweep <= 0) return;
    final paint = _stroke(fill, _band);
    final start = gradientStart;
    if (start != null) {
      // Der Verlauf liegt über dem ganzen Bogen; die Füllung legt ihn frei.
      paint.shader = SweepGradient(
        endAngle: _sweep,
        colors: [start, fill],
        transform: const GradientRotation(_start),
      ).createShader(rect);
    }
    canvas.drawArc(rect, _start, sweep, false, paint);
    final contour = edge;
    if (contour == null) return;
    for (final offset in const [
      -_band / 2 + _edgeWidth / 2,
      _band / 2 - _edgeWidth / 2,
    ]) {
      canvas.drawArc(
        Rect.fromCircle(center: centre, radius: radius + offset),
        _start,
        sweep,
        false,
        _stroke(contour, _edgeWidth),
      );
    }
  }

  static Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.butt;

  @override
  bool shouldRepaint(_MiniArcPainter old) =>
      old.progress != progress ||
      old.track != track ||
      old.fill != fill ||
      old.gradientStart != gradientStart ||
      old.edge != edge;
}

/// Die drei Farbmarken der Makros im Kleinformat, 4 × 4 mit Radius 1, in
/// fester Reihenfolge Protein, Kohlenhydrate, Fett. In allen Welten gleich.
class _MiniMacros extends StatelessWidget {
  const _MiniMacros({super.key});

  static const _mark = 4.0;
  static const _gap = 2.0;
  static const _radius = BorderRadius.all(Radius.circular(1));

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, color) in [
          colors.protein,
          colors.carbohydrate,
          colors.fat,
        ].indexed) ...[
          if (i > 0) const SizedBox(width: _gap),
          SizedBox.square(
            dimension: _mark,
            child: DecoratedBox(
              decoration: BoxDecoration(color: color, borderRadius: _radius),
            ),
          ),
        ],
      ],
    );
  }
}

/// Kontur einer Signalfläche: hell und in HC sichtbar, sonst keine.
Border? _signalContour(GainerColors colors) =>
    colors.signalEdge == colors.signal
    ? null
    : Border.all(color: colors.signalEdge);

/// Signaltaste im Kleinformat: Signalfläche mit Tintenkontur (hell, HC) und
/// einer Zeile in `onSignal` als Beschriftung.
class _MiniKey extends StatelessWidget {
  const _MiniKey({super.key});

  static const size = Size(40, 20);

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    // Tastenradius 12 bei 56 pt Höhe, im Maßstab der Vorschau.
    final radius = BorderRadius.circular(
      GainerRadii.key * size.height / GainerSizes.key,
    );
    return SizedBox.fromSize(
      size: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.signal,
          border: _signalContour(colors),
          borderRadius: radius,
        ),
        child: Center(
          child: SizedBox(
            width: 16,
            height: 3,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.onSignal,
                borderRadius: const BorderRadius.all(Radius.circular(1.5)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Erledigtes Haken-Quadrat im Kleinformat: Signal mit Tintenhaken.
class _MiniCheck extends StatelessWidget {
  const _MiniCheck({super.key});

  static const size = 12.0;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    // Haken-Radius 8 bei 40 pt, im Maßstab der Vorschau.
    final radius = BorderRadius.circular(
      GainerRadii.check * size / GainerSizes.setCheck,
    );
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.signal,
          border: _signalContour(colors),
          borderRadius: radius,
        ),
        child: Center(
          child: GainerGlyphIcon(
            GainerGlyph.squareCheck,
            size: 10,
            color: colors.onSignal,
          ),
        ),
      ),
    );
  }
}
