import 'package:flutter/cupertino.dart';

import '../theme.dart';
import 'gainer_glow.dart';
import 'gainer_kennung.dart';

/// Jetzt-Panel (R5 D.5): das, was gerade dran ist, etwa das heutige Training
/// in der Übersicht oder die aktuelle Übung. Je Screen höchstens eins.
///
/// - Panel auf `surface` mit 1-px-Kante `edge`, Radius 12, Panelabstand.
/// - Kopfzeile: [kicker] als Kicker-Kennung („HEUTE · TRAINING“), rechts
///   [trailing] (etwa die Werkzeugtaste „…“).
/// - [title] in `titleLarge` (24/28, 600) als Überschrift, darunter [meta]
///   in `meta` Sekundärtext, dann [child].
/// - [action] als einzige Taste in voller Breite; sie darf die Signaltaste
///   sein.
///
/// Der Glow (`GainerGlow`) liegt nur in Mitternacht dunkel, Sheet und
/// Fenster unter dem Inhalt. Ohne Glow hebt sich das Panel über Lage,
/// Titelgröße und die eine Taste ab.
class GainerNowPanel extends StatelessWidget {
  const GainerNowPanel({
    required this.kicker,
    required this.title,
    this.meta,
    this.trailing,
    this.child,
    this.action,
    super.key,
  });

  /// Kicker über dem Titel in normaler Schreibung, etwa „Heute · Training“.
  final String kicker;
  final String title;
  final String? meta;
  final Widget? trailing;
  final Widget? child;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    const radius = BorderRadius.all(Radius.circular(GainerRadii.panel));
    return Container(
      decoration: BoxDecoration(color: colors.surface, borderRadius: radius),
      foregroundDecoration: BoxDecoration(
        border: Border.all(color: colors.edge),
        borderRadius: radius,
      ),
      child: GainerGlow(
        child: Padding(
          padding: GainerSpacing.panelPadding,
          child: _content(colors),
        ),
      ),
    );
  }

  Widget _content(GainerColors colors) {
    final end = trailing;
    final details = meta;
    final body = child;
    final key = action;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: GainerKennung(kicker, kicker: true)),
            if (end != null) ...[const SizedBox(width: GainerSpacing.xs), end],
          ],
        ),
        const SizedBox(height: GainerSpacing.xs),
        Semantics(
          header: true,
          child: Text(
            title,
            style: GainerTypography.titleLarge.copyWith(
              color: colors.primaryText,
            ),
          ),
        ),
        if (details != null) ...[
          const SizedBox(height: GainerSpacing.xxs),
          Text(
            details,
            style: GainerTypography.meta.copyWith(color: colors.secondaryText),
          ),
        ],
        if (body != null) ...[const SizedBox(height: GainerSpacing.s), body],
        if (key != null) ...[const SizedBox(height: GainerSpacing.m), key],
      ],
    );
  }
}
