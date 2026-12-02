import 'package:flutter/cupertino.dart';

import '../theme.dart';
import 'gainer_pill_button.dart';
import 'gainer_sheet.dart';
import 'gainer_toolbar_button.dart';

/// Leiste über der Ziffernblock-Tastatur für Fokuswechsel zwischen
/// Satzfeldern (Spec 6.1): Zurück und Weiter als Werkzeugtasten links,
/// rechts „Tastatur ausblenden“ und „Fertig“ als kompakte tonale Taste.
/// Ein fehlender Callback deaktiviert die zugehörige Taste.
class GainerNumericAccessoryBar extends StatelessWidget {
  const GainerNumericAccessoryBar({
    this.onPrevious,
    this.onNext,
    this.onDone,
    this.onHideKeyboard,
    super.key,
  });

  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback? onDone;
  final VoidCallback? onHideKeyboard;

  /// Höhe: Werkzeugtasten 44 mit je 4 pt Rand.
  static const height = GainerSizes.toolKey + 2 * GainerSpacing.xxs;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.separator, width: 0.5)),
      ),
      child: SizedBox(
        height: height,
        // Wie der Sheet-Kopf wächst die Leiste nur begrenzt mit der Schrift,
        // damit „Fertig“ neben den Werkzeugtasten Platz behält.
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: GainerSpacing.xs,
              vertical: GainerSpacing.xxs,
            ),
            child: Row(
              children: [
                GainerToolbarButton(
                  icon: CupertinoIcons.chevron_up,
                  semanticLabel: 'Zurück',
                  onPressed: onPrevious,
                ),
                const SizedBox(width: GainerSpacing.xs),
                GainerToolbarButton(
                  icon: CupertinoIcons.chevron_down,
                  semanticLabel: 'Weiter',
                  onPressed: onNext,
                ),
                const Spacer(),
                GainerToolbarButton(
                  icon: CupertinoIcons.keyboard_chevron_compact_down,
                  semanticLabel: 'Tastatur ausblenden',
                  onPressed: onHideKeyboard,
                ),
                const SizedBox(width: GainerSpacing.xs),
                // Kompakt wie eine Kopftaste: 36 hoch in 44 Trefferfläche.
                GainerHeaderActionScope(
                  child: GainerPillButton(
                    label: 'Fertig',
                    variant: GainerPillVariant.tonal,
                    onPressed: onDone,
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
