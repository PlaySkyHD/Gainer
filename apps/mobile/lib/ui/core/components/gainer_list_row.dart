import 'package:flutter/cupertino.dart';

import '../theme.dart';
import 'gainer_pressable.dart';

/// Zeile mit optionalem Icon links, Titel und Untertitel, rechts Wert oder `trailing` (z. B. Switch) und optionalem Pfeil.
/// `value` und `trailing` schließen sich aus.
///
/// Mit `onTap` hebt sich die Zeile beim Aufsetzen des Fingers grau hervor wie
/// eine iOS-Tabellenzelle. `enabled: false` zeigt eine sonst tippbare Zeile
/// blass und für VoiceOver als deaktiviert; `isDestructive` färbt Titel und
/// Icon rot (Abmelden, Trennen); `selected` macht sie zur Auswahlzeile mit
/// Haken. Eine Zeile ohne `onTap` mit `trailing`-Bedienelement (Switch) liest
/// VoiceOver zusammen mit dem Titel als ein Element.
class GainerListRow extends StatelessWidget {
  const GainerListRow({
    required this.title,
    this.subtitle,
    this.leadingIcon,
    this.leadingIconBackground,
    this.value,
    this.valueColor,
    this.trailing,
    this.showChevron = false,
    this.onTap,
    this.enabled = true,
    this.isDestructive = false,
    this.isAction = false,
    this.selected,
    this.onLongPress,
    this.longPressLabel = 'Optionen',
    super.key,
  }) : assert(
         value == null || trailing == null,
         'value und trailing schließen sich aus.',
       );

  final String title;
  final String? subtitle;
  final IconData? leadingIcon;

  /// Hintergrund eines gerundeten Icon-Containers; ohne Wert steht das Icon frei in Akzentfarbe.
  final Color? leadingIconBackground;
  final String? value;

  /// Farbe des Werts; Standard ist Sekundärtext. Akzent zeigt etwa ein
  /// aufgeklapptes Datum an.
  final Color? valueColor;
  final Widget? trailing;
  final bool showChevron;
  final VoidCallback? onTap;

  /// false: Zeile blass, nicht tippbar und für VoiceOver deaktiviert, etwa
  /// „Jetzt synchronisieren“ ohne Verbindung. Den Grund erklärt `subtitle`.
  final bool enabled;

  /// Aktionszeile wie in iOS-Formularen: Titel in Akzentfarbe.
  final bool isAction;

  /// Rote Aktion wie „Abmelden“ oder „Verbindung trennen“.
  final bool isDestructive;

  /// Auswahlzeile: true zeigt einen Haken, false nichts; null ist keine
  /// Auswahlzeile. VoiceOver sagt den Zustand als „ausgewählt“ an.
  final bool? selected;

  /// Langes Drücken auf eine tippbare Zeile, etwa ein Kontext-Sheet: mit
  /// Haptik und für VoiceOver als Aktion [longPressLabel]. Wirkt nur
  /// zusammen mit `onTap`.
  final VoidCallback? onLongPress;

  /// Name der VoiceOver-Aktion für [onLongPress].
  final String longPressLabel;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: GainerSpacing.m,
          vertical: 11,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Bei sehr großer Schrift steht der Wert unter dem Titel, statt
            // den Titel mitten im Wort umzubrechen.
            final stacked =
                value != null &&
                MediaQuery.textScalerOf(context).scale(17) >= 17 * 1.5;
            if (stacked) {
              return Row(
                children: [
                  ..._leading(colors),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _texts(colors),
                        Text(
                          value!,
                          style: GainerTypography.value.copyWith(
                            color: valueColor ?? colors.secondaryText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ..._trailing(
                    context,
                    colors,
                    constraints,
                    includeValue: false,
                  ),
                ],
              );
            }
            return Row(
              children: [
                ..._leading(colors),
                Expanded(child: _texts(colors)),
                ..._trailing(context, colors, constraints),
              ],
            );
          },
        ),
      ),
    );
    return _withSwitchSemantics(_interactive(row));
  }

  /// Rot für Destruktives, blass wenn deaktiviert.
  Color _tinted(GainerColors colors, Color normal) {
    if (!enabled) return colors.placeholderText;
    return isDestructive ? colors.destructive : normal;
  }

  List<Widget> _leading(GainerColors colors) {
    final icon = leadingIcon;
    if (icon == null) return const [];
    return [
      _LeadingIcon(
        icon: icon,
        background: leadingIconBackground,
        color: _tinted(colors, colors.accent),
        onBackground: enabled ? colors.onAccent : colors.placeholderText,
      ),
      const SizedBox(width: GainerSpacing.s),
    ];
  }

  Widget _texts(GainerColors colors) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GainerTypography.body.copyWith(
            color: _tinted(
              colors,
              isAction ? colors.accent : colors.primaryText,
            ),
          ),
        ),
        if (subtitle case final text?)
          Text(
            text,
            style: GainerTypography.label.copyWith(color: colors.secondaryText),
          ),
      ],
    );
  }

  /// Wert, Bedienelement, Haken und Pfeil rechts.
  List<Widget> _trailing(
    BuildContext context,
    GainerColors colors,
    BoxConstraints constraints, {
    bool includeValue = true,
  }) {
    Widget spaced(Widget child) => Padding(
      padding: const EdgeInsets.only(left: GainerSpacing.xs),
      child: child,
    );
    return [
      if (value case final text? when includeValue)
        ConstrainedBox(
          // Long values wrap instead of overflowing the row.
          constraints: BoxConstraints(maxWidth: constraints.maxWidth * 0.6),
          child: spaced(
            Text(
              text,
              textAlign: TextAlign.end,
              style: GainerTypography.value.copyWith(
                color: valueColor ?? colors.secondaryText,
              ),
            ),
          ),
        ),
      if (trailing case final widget?) spaced(widget),
      if (selected == true)
        spaced(
          Icon(
            CupertinoIcons.checkmark_alt,
            size: GainerDesign.glyph(context, 20),
            color: enabled ? colors.accent : colors.placeholderText,
          ),
        ),
      if (showChevron)
        spaced(
          Icon(
            CupertinoIcons.chevron_forward,
            size: GainerDesign.glyph(context, 16),
            color: colors.secondaryText,
          ),
        ),
    ];
  }

  /// Tippbare Zeile mit Druckzustand; sonst nur die passende Semantik.
  Widget _interactive(Widget row) {
    final tap = enabled ? onTap : null;
    if (tap != null) {
      return GainerPressable(
        onTap: tap,
        onLongPress: onLongPress,
        longPressLabel: longPressLabel,
        selected: selected,
        child: row,
      );
    }
    if (onTap == null && enabled && selected == null) return row;
    // Button ist nur, was eine Aktion hat; deaktiviert bleibt es ein
    // gedimmter Button. Reine Infozeilen werden nie zum Button.
    return Semantics(
      container: true,
      button: onTap != null ? true : null,
      enabled: enabled ? null : false,
      selected: selected,
      child: row,
    );
  }

  /// Ein Switch ohne eigene Zeilenaktion wird mit dem Titel ein Element;
  /// hat die Zeile selbst eine Aktion, bleiben beide getrennt bedienbar.
  Widget _withSwitchSemantics(Widget result) {
    if (trailing != null && onTap == null) {
      return MergeSemantics(child: result);
    }
    return result;
  }
}

class _LeadingIcon extends StatelessWidget {
  const _LeadingIcon({
    required this.icon,
    required this.background,
    required this.color,
    required this.onBackground,
  });

  final IconData icon;
  final Color? background;
  final Color color;
  final Color onBackground;

  @override
  Widget build(BuildContext context) {
    final tile = background;
    if (tile == null) {
      return Icon(icon, size: GainerDesign.glyph(context, 22), color: color);
    }
    final side = GainerDesign.glyph(context, 28);
    return Container(
      width: side,
      height: side,
      decoration: BoxDecoration(
        color: tile,
        borderRadius: BorderRadius.circular(8),
      ),
      alignment: Alignment.center,
      child: Icon(
        icon,
        size: GainerDesign.glyph(context, 16),
        color: onBackground,
      ),
    );
  }
}
