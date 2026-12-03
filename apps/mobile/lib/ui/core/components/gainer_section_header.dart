import 'package:flutter/cupertino.dart';

import '../theme.dart';
import 'gainer_kennung.dart';

/// Abschnittstitel (R5 D.3): links der Titel in Geist `headline` (600,
/// 17/22) in Textfarbe und normaler Schreibung, als Überschrift für
/// VoiceOver; rechts ein optionaler Wert wie „380 kcal“ in `meta` mit
/// Ziffern fester Breite auf der Grundlinie und ganz rechts eine optionale
/// [action], etwa die Werkzeugtaste „+“ je Mahlzeit.
///
/// Mono-Kennungen bleiben für Panelköpfe (`GainerPanelHeader`), den
/// Eyebrow des Scaffolds, Satz-Chips, Spaltenköpfe und das Anzeigefenster.
class GainerSectionHeader extends StatelessWidget {
  const GainerSectionHeader({
    required this.title,
    this.trailing,
    this.action,
    super.key,
  });

  final String title;

  /// Rechtsbündiger Wert in `meta` mit Ziffern fester Breite.
  final String? trailing;

  /// Widget ganz rechts, etwa eine Werkzeugtaste (44 × 44).
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final extra = trailing;
    final end = action;
    final heading = extra == null
        ? _Heading(title: title)
        // Der Wert nimmt höchstens die halbe Breite und bricht bei großer
        // Schrift um („2 Trainings“ bei 2,0 auf 320 pt); der Titel bekommt
        // den Rest. Ohne Breitengrenze bleibt auch die Hälfte unbegrenzt.
        : LayoutBuilder(
            builder: (context, constraints) => _Heading(
              title: title,
              value: extra,
              valueMaxWidth: constraints.maxWidth / 2,
            ),
          );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: GainerSpacing.xxs),
      child: end == null
          ? heading
          : Row(
              children: [
                Expanded(child: heading),
                const SizedBox(width: GainerSpacing.xs),
                // Eigener Knoten: Die Taste verschmilzt weder mit dem Wert
                // noch mit Zeilen ohne eigene Tippaktion.
                Semantics(container: true, child: end),
              ],
            ),
    );
  }
}

/// Titel und Wert auf einer Grundlinie.
class _Heading extends StatelessWidget {
  const _Heading({required this.title, this.value, this.valueMaxWidth});

  final String title;
  final String? value;
  final double? valueMaxWidth;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final extra = value;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(child: gainerSectionTitle(context, title)),
        if (extra != null) ...[
          const SizedBox(width: GainerSpacing.xs),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: valueMaxWidth ?? double.infinity,
            ),
            // Eigener Knoten nach dem Titel, keine Überschrift.
            child: Semantics(
              container: true,
              child: Text(
                extra,
                textAlign: TextAlign.end,
                style: GainerTypography.meta.copyWith(
                  color: colors.secondaryText,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Titel eines Abschnittskopfs: Geist `headline` in Textfarbe, als
/// Überschrift (R5 D.3).
Widget gainerSectionTitle(BuildContext context, String title) =>
    GainerSectionTitle(title);

/// Abschnittstitel in Geist `headline` (600, 17/22) in Textfarbe und
/// normaler Schreibung, für VoiceOver eine Überschrift (R5 D.3). Steht in
/// [GainerSectionHeader] und überall, wo ein Abschnitt ohne Kopfzeile einen
/// Titel braucht.
///
/// Der Titel ist ein eigener Knoten: Wert, Aktion und folgende Zeilen ohne
/// eigene Tippaktion verschmelzen nicht in die Überschrift.
class GainerSectionTitle extends StatelessWidget {
  const GainerSectionTitle(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    header: true,
    child: Text(
      title,
      style: GainerTypography.headline.copyWith(
        color: GainerDesign.colorsOf(context).primaryText,
      ),
    ),
  );
}

/// Kennung eines Panelkopfs: [GainerKennung], wenn [kennung] die Regel
/// erfüllt ([kennungFits]), sonst Geist `footnote` 500 in `secondaryText`
/// (Spec 4.3, Punkt 3). Mit [kicker] färbt die Kennung in `colors.kicker`.
Widget gainerPanelKennung(
  BuildContext context,
  String kennung, {
  bool kicker = false,
}) {
  if (kennungFits(kennung)) return GainerKennung(kennung, kicker: kicker);
  final colors = GainerDesign.colorsOf(context);
  return Text(
    kennung,
    style: GainerTypography.footnote.copyWith(
      color: kicker ? colors.kicker : colors.secondaryText,
    ),
  );
}
