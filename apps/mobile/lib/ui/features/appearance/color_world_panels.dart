import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../core/components/components.dart';
import '../../core/theme.dart';
import 'appearance_texts.dart';

/// Farbwelt-Auswahl der Seite „Darstellung“ (Spec 8.3): ein Panel je Welt
/// aus `GainerColorWorlds.all`, untereinander. Ein Tipp wählt die Welt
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
    final worlds = GainerColorWorlds.all;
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
/// Das gewählte Panel trägt seine Kante in Textfarbe mit 1,5 pt. VoiceOver
/// liest ein Element, etwa „Mint, wie das App-Symbol“, mit „ausgewählt“ in
/// einer exklusiven Gruppe.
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
                ? Border.all(color: colors.primaryText, width: 1.5)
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

/// Vorschau einer Farbwelt, 104 × 64: links Dunkel, rechts Hell, je unter
/// `GainerDesign.preview` mit Signaltaste, Segmentskala mit Zeiger und
/// erledigtem Haken-Quadrat. Mit „Kontrast erhöhen“ zeigt sie die
/// HC-Paletten. Rein visuell, VoiceOver liest den Namen des Panels.
class ColorWorldPreview extends StatelessWidget {
  const ColorWorldPreview({required this.world, super.key});

  final GainerColorWorld world;

  static const size = Size(104, 64);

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

/// Eine Hälfte der Vorschau auf der Seitenfläche ihrer Palette.
///
/// Taste und Haken stehen im Kleinformat (40 × 20 bzw. 12 × 12), weil die
/// Bausteine selbst eine Trefferfläche von 44 pt haben. Die Skala ist die
/// echte Segmentskala (Spur 4 pt, Zeiger 2 × 12), so breit wie die Hälfte.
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
            _MiniKey(),
            GainerScale(
              progress: 0.6,
              emphasis: GainerScaleEmphasis.segmented,
              segments: 3,
              semanticsLabel: '',
            ),
            _MiniCheck(),
          ],
        ),
      ),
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
  const _MiniKey();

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
  const _MiniCheck();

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
