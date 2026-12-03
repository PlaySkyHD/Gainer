import 'package:flutter/cupertino.dart';

import '../theme.dart';
import 'gainer_pressable.dart';
import 'gainer_text_action.dart';

/// Listenzeile (Spec 6.2), mindestens 52 hoch: optionales SF Symbol links
/// (22 pt in Textfarbe, ohne Kachel), Titel und Untertitel, rechts Wert oder
/// `trailing` (z. B. Schalter) und optionaler Chevron in Steuerfarbe.
/// `value` und `trailing` schließen sich aus.
///
/// Mit `onTap` hebt sich die Zeile beim Aufsetzen des Fingers hervor
/// (`highlight`). `enabled: false` zeigt eine sonst tippbare Zeile blass und
/// für VoiceOver als deaktiviert; `isDestructive` färbt Titel und Symbol rot
/// (Abmelden, Trennen); `selected` macht sie zur Auswahlzeile mit Haken;
/// `expanded` zur aufklappbaren Zeile mit drehendem Chevron. Eine Zeile ohne
/// `onTap` mit `trailing`-Bedienelement (Schalter) liest VoiceOver zusammen
/// mit dem Titel als ein Element.
/// Mindesthöhe einer Zeile.
const double _minHeight = 52;

class GainerListRow extends StatelessWidget {
  const GainerListRow({
    required this.title,
    this.subtitle,
    this.leadingIcon,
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
    this.expanded,
    this.prominent = false,
    super.key,
  }) : assert(
         value == null || trailing == null,
         'value und trailing schließen sich aus.',
       );

  final String title;
  final String? subtitle;
  final IconData? leadingIcon;

  final String? value;

  /// Farbe des Werts; Standard ist Sekundärtext, aufgeklappt Textfarbe.
  final Color? valueColor;
  final Widget? trailing;
  final bool showChevron;
  final VoidCallback? onTap;

  /// false: Zeile blass, nicht tippbar und für VoiceOver deaktiviert, etwa
  /// „Jetzt synchronisieren“ ohne Verbindung. Den Grund erklärt `subtitle`.
  final bool enabled;

  /// Aktionszeile: Titel 500 in Textfarbe (R5 E #6), davor [leadingIcon] im
  /// Aktionsrahmen (ohne Symbol ein Pfeil), damit die Aktion ohne Farbe
  /// erkennbar ist.
  final bool isAction;

  /// Inhaltszeile wie eine Speise oder ein Plan: Titel in `headline` (600),
  /// lauter als Aktionen in 500 (R5 E #6).
  final bool prominent;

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

  /// Aufklappbare Zeile (etwa eine Datumszeile): `false` zeigt den Chevron
  /// nach rechts, `true` dreht ihn nach unten und setzt den Wert in
  /// Textfarbe 600. VoiceOver meldet den Zustand. `null` ist nicht
  /// aufklappbar.
  final bool? expanded;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: _minHeight),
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
                        Text(value!, style: _valueStyle(colors)),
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
    final result = _withSwitchSemantics(_interactive(row));
    final open = expanded;
    if (open == null) return result;
    return Semantics(expanded: enabled ? open : null, child: result);
  }

  TextStyle _valueStyle(GainerColors colors) {
    final open = expanded ?? false;
    return GainerTypography.value.copyWith(
      color: valueColor ?? (open ? colors.primaryText : colors.secondaryText),
      fontWeight: open && valueColor == null ? FontWeight.w600 : null,
    );
  }

  /// Rot für Destruktives, blass wenn deaktiviert.
  Color _tinted(GainerColors colors, Color normal) {
    if (!enabled) return colors.disabledText;
    return isDestructive ? colors.destructive : normal;
  }

  List<Widget> _leading(GainerColors colors) {
    final icon = leadingIcon;
    final tint = _tinted(colors, colors.accent);
    if (isAction) {
      // Aktionen tragen ihr Symbol im Aktionsrahmen (Spec 3.4), damit sie
      // wie „Hinzufügen“ ohne Farbe als Aktion erkennbar sind.
      return [
        GainerActionGlyph(icon ?? CupertinoIcons.arrow_right, color: tint),
        const SizedBox(width: GainerSpacing.s),
      ];
    }
    if (icon == null) return const [];
    return [
      Builder(
        builder: (context) =>
            Icon(icon, size: GainerDesign.glyph(context, 22), color: tint),
      ),
      const SizedBox(width: GainerSpacing.s),
    ];
  }

  TextStyle _titleStyle(GainerColors colors) {
    if (prominent) {
      return GainerTypography.headline.copyWith(
        color: _tinted(colors, colors.primaryText),
      );
    }
    return GainerTypography.body.copyWith(
      color: _tinted(colors, isAction ? colors.accent : colors.primaryText),
      fontWeight: isAction ? FontWeight.w500 : null,
    );
  }

  Widget _texts(GainerColors colors) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: _titleStyle(colors)),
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
            Text(text, textAlign: TextAlign.end, style: _valueStyle(colors)),
          ),
        ),
      if (trailing case final widget?) spaced(widget),
      if (selected == true)
        spaced(
          Icon(
            CupertinoIcons.checkmark_alt,
            size: GainerDesign.glyph(context, 20),
            color: enabled ? colors.accent : colors.disabledText,
          ),
        ),
      if (expanded case final open?)
        spaced(
          AnimatedRotation(
            turns: open ? 0.25 : 0,
            duration: (MediaQuery.maybeDisableAnimationsOf(context) ?? false)
                ? Duration.zero
                : const Duration(milliseconds: 160),
            curve: Curves.easeOutCubic,
            child: _chevron(context, colors),
          ),
        )
      else if (showChevron)
        spaced(_chevron(context, colors)),
    ];
  }

  Widget _chevron(BuildContext context, GainerColors colors) => Icon(
    CupertinoIcons.chevron_forward,
    size: GainerDesign.glyph(context, 16),
    color: enabled ? colors.control : colors.disabledText,
  );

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
