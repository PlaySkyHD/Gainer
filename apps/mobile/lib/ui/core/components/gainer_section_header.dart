import 'package:flutter/cupertino.dart';

import '../theme.dart';
import 'gainer_kennung.dart';

/// Abschnittsüberschrift: links der Titel, rechts ein optionaler Wert wie
/// „380 kcal“ (Spec 6.2).
///
/// Erfüllt der Titel die Kennungsregel ([kennungFits]), steht er als
/// [GainerKennung] („ERNÄHRUNG“). Sonst fällt er ohne Assert auf Geist
/// `footnote` 500 in `secondaryText` und normaler Schreibung zurück, auch bei
/// dynamischen Texten wie „Vorschlag prüfen · Open Food Facts“.
class GainerSectionHeader extends StatelessWidget {
  const GainerSectionHeader({required this.title, this.trailing, super.key});

  final String title;

  /// Rechtsbündiger Wert in `value` mit Ziffern fester Breite.
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final extra = trailing;
    Widget row({double? trailingMaxWidth}) => Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(child: gainerSectionTitle(context, title)),
        if (extra != null) ...[
          const SizedBox(width: GainerSpacing.xs),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: trailingMaxWidth ?? double.infinity,
            ),
            child: Text(
              extra,
              textAlign: TextAlign.end,
              style: GainerTypography.value.copyWith(
                color: colors.secondaryText,
              ),
            ),
          ),
        ],
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: GainerSpacing.xxs),
      // Der Wert nimmt höchstens die halbe Breite und bricht bei großer
      // Schrift um („2 Trainings“ bei 2,0 auf 320 pt); der Titel bekommt den
      // Rest. Ohne Wert genügt die Zeile.
      child: extra == null
          ? row()
          : LayoutBuilder(
              builder: (context, constraints) => row(
                trailingMaxWidth: constraints.hasBoundedWidth
                    ? constraints.maxWidth / 2
                    : null,
              ),
            ),
    );
  }
}

/// Titel eines Abschnittskopfs: Kennung, wenn [title] die Regel erfüllt,
/// sonst Geist `footnote` 500 in `secondaryText` (Spec 4.3, Punkt 3).
Widget gainerSectionTitle(BuildContext context, String title) {
  if (kennungFits(title)) return GainerKennung(title);
  return Text(
    title,
    style: GainerTypography.footnote.copyWith(
      color: GainerDesign.colorsOf(context).secondaryText,
    ),
  );
}
