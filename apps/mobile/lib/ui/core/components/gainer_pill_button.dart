import 'package:flutter/cupertino.dart';

import '../theme.dart';
import 'gainer_sheet.dart';

enum GainerPillVariant { filled, tonal, destructive }

/// Pillenförmiger Button. `filled` ist die Abschlussaktion, `destructive` markiert Löschen.
/// Im Ladezustand ist der Button deaktiviert und zeigt statt des Labels einen Spinner;
/// das Label bleibt unsichtbar im Layout, damit sich die Breite nicht ändert.
class GainerPillButton extends StatelessWidget {
  const GainerPillButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.variant = GainerPillVariant.filled,
    this.expand = false,
    this.compact = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final GainerPillVariant variant;

  /// Füllt die verfügbare Breite, etwa für gestapelte Dialogaktionen.
  final bool expand;

  /// Weniger Innenabstand für mehrere Buttons nebeneinander, etwa
  /// Schnellknöpfe in einer Karte.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final enabled = onPressed != null && !isLoading;
    final (background, foreground) = switch (variant) {
      GainerPillVariant.filled => (colors.accentFill, colors.onAccent),
      GainerPillVariant.tonal => (colors.elevatedSurface, colors.accent),
      GainerPillVariant.destructive => (
        colors.elevatedSurface,
        colors.destructive,
      ),
    };
    // Deaktiviert bleibt ein Hauptknopf als blasse Akzentfläche erkennbar,
    // statt wie ein grauer, aktiver Knopf zu wirken.
    final filled = variant == GainerPillVariant.filled;
    final contentColor = enabled || isLoading
        ? foreground
        : filled
        ? foreground.withValues(alpha: 0.75)
        : colors.placeholderText;
    final disabledFill = filled
        ? background.withValues(alpha: 0.35)
        : colors.elevatedSurface;
    if (GainerHeaderActionScope.of(context)) {
      return _headerAction(
        colors,
        enabled: enabled,
        background: background,
        foreground: foreground,
        contentColor: contentColor,
        disabledFill: disabledFill,
      );
    }
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon case final symbol?) ...[
          Icon(symbol, size: 18, color: contentColor),
          const SizedBox(width: GainerSpacing.xs),
        ],
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: GainerTypography.body.copyWith(
              fontWeight: FontWeight.w600,
              color: contentColor,
            ),
          ),
        ),
      ],
    );
    // Der sichtbare Inhalt ist von der Semantik ausgeschlossen; das Label
    // kommt deshalb immer von hier, sonst bliebe der Button für VoiceOver
    // namenlos.
    final button = Semantics(
      label: isLoading ? '$label, lädt' : label,
      child: CupertinoButton(
        minimumSize: const Size.square(GainerRadii.iconButtonDiameter),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? GainerSpacing.s : GainerSpacing.l,
        ),
        color: enabled || isLoading ? background : disabledFill,
        disabledColor: enabled || isLoading ? background : disabledFill,
        borderRadius: GainerRadii.pill,
        onPressed: enabled ? onPressed : null,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Opacity(
              opacity: isLoading ? 0 : 1,
              child: ExcludeSemantics(child: content),
            ),
            if (isLoading) CupertinoActivityIndicator(color: foreground),
          ],
        ),
      ),
    );
    if (!expand) return button;
    return SizedBox(width: double.infinity, child: button);
  }

  /// In einer Kopfzeile: 34 pt hohe Kapsel mit 15-pt-Text in einer
  /// 44-pt-Trefferfläche, rechts bündig wie „Fertig“ in iOS.
  Widget _headerAction(
    GainerColors colors, {
    required bool enabled,
    required Color background,
    required Color foreground,
    required Color contentColor,
    required Color disabledFill,
  }) {
    final fill = enabled || isLoading ? background : disabledFill;
    return Semantics(
      button: true,
      enabled: enabled,
      label: isLoading ? '$label, lädt' : label,
      excludeSemantics: true,
      child: CupertinoButton(
        padding: EdgeInsets.zero,
        minimumSize: const Size(44, 44),
        onPressed: enabled ? onPressed : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: GainerRadii.pill,
          ),
          child: Center(
            widthFactor: 1,
            child: isLoading
                ? CupertinoActivityIndicator(color: foreground, radius: 8)
                : Text(
                    label,
                    maxLines: 1,
                    style: GainerTypography.body.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: contentColor,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
