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

/// Schwebende, stark gerundete Tableiste mit dauerhaft beschrifteten Icons.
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
    // Wie die iOS-Tableiste wachsen die Beschriftungen nicht mit.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.0,
      child: Container(
        height: 64,
        padding: const EdgeInsets.all(GainerSpacing.xs - 2),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: GainerRadii.pill,
          border: Border.all(color: colors.separator, width: 0.5),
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
    final foreground = selected ? colors.accent : colors.secondaryText;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return GainerPressable(
      semanticLabel: item.label,
      tooltip: item.label,
      selected: selected,
      effect: GainerPressEffect.dim,
      onTap: onTap,
      child: AnimatedContainer(
        duration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: selected ? colors.elevatedSurface : null,
          borderRadius: GainerRadii.pill,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (item.glyph case final glyph?)
              GainerGlyphIcon(glyph, size: 23, color: foreground)
            else
              Icon(item.icon, size: 22, color: foreground),
            const SizedBox(height: 2),
            // Lange Beschriftungen schrumpfen statt ineinanderzulaufen.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                item.label,
                maxLines: 1,
                style: GainerTypography.caption.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
