import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';

import '../theme.dart';
import 'gainer_glyphs.dart';
import 'gainer_pressable.dart';

/// Ein Eintrag der schwebenden Tableiste.
final class GainerTabItem {
  const GainerTabItem({required this.label, required this.icon, this.glyph});

  final String label;
  final IconData icon;

  /// Ersetzt [icon] durch ein gezeichnetes Symbol.
  final GainerGlyph? glyph;
}

/// Überblenden der Umkehrung beim Tabwechsel; die Fläche gleitet nicht.
const _fade = Duration(milliseconds: 120);

/// Schwebende Tableiste (Spec 6.2): 62 hoch, Radius 18, Panelfläche zu 94 %
/// mit Unschärfe, 1-px-Kante und Schatten. Der gewählte Tab ist eine
/// Umkehrung (66 × 50, Radius 12), die übrigen stehen in Sekundärtext. Die
/// Beschriftungen sind dauerhaft sichtbar und wachsen nicht mit.
class GainerFloatingTabBar extends StatelessWidget {
  const GainerFloatingTabBar({
    required this.items,
    required this.currentIndex,
    required this.onTap,
    super.key,
  });

  final List<GainerTabItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final radius = BorderRadius.circular(GainerRadii.tabBar);
    // Wie die iOS-Tableiste wachsen die Beschriftungen nicht mit.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.0,
      child: Container(
        height: GainerSizes.tabBar,
        // Der Schatten liegt außerhalb des Zuschnitts für die Unschärfe.
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: GainerShadows.floating(
            MediaQuery.platformBrightnessOf(context),
          ),
        ),
        foregroundDecoration: BoxDecoration(
          border: Border.all(color: colors.edge),
          borderRadius: radius,
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: ColoredBox(
              color: colors.surface.withValues(alpha: 0.94),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: GainerSpacing.xxs,
                ),
                child: Row(
                  children: [
                    for (var i = 0; i < items.length; i++)
                      Expanded(
                        child: _TabItem(
                          item: items[i],
                          selected: i == currentIndex,
                          onTap: () => onTap(i),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TabItem extends StatelessWidget {
  const _TabItem({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final GainerTabItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final foreground = selected ? colors.onAccent : colors.secondaryText;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final duration = reduceMotion ? Duration.zero : _fade;
    const size = GainerSizes.tabSelection;
    return GainerPressable(
      semanticLabel: item.label,
      tooltip: item.label,
      selected: selected,
      effect: GainerPressEffect.dim,
      onTap: onTap,
      child: Center(
        child: ConstrainedBox(
          // Bei schmalen Bildschirmen wird die Umkehrung schmaler statt
          // überzulaufen.
          constraints: BoxConstraints(maxWidth: size.width),
          child: AnimatedContainer(
            duration: duration,
            curve: Curves.easeOut,
            width: double.infinity,
            height: size.height,
            decoration: BoxDecoration(
              // Nicht gewählt bleibt dieselbe Fläche, nur durchsichtig: so
              // blendet die Umkehrung über, statt zu springen.
              color: selected
                  ? colors.accent
                  : colors.accent.withValues(alpha: 0),
              borderRadius: BorderRadius.circular(GainerRadii.tabSelection),
            ),
            child: TweenAnimationBuilder<Color?>(
              tween: ColorTween(end: foreground),
              duration: duration,
              curve: Curves.easeOut,
              builder: (context, color, _) => Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (item.glyph case final glyph?)
                    GainerGlyphIcon(glyph, size: 23, color: color)
                  else
                    Icon(item.icon, size: 22, color: color),
                  const SizedBox(height: 2),
                  // Lange Beschriftungen schrumpfen statt ineinanderzulaufen.
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        item.label,
                        maxLines: 1,
                        style: GainerTypography.tabLabel.copyWith(color: color),
                      ),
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
