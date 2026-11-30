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
    this.trailing,
    this.showChevron = false,
    this.onTap,
    this.enabled = true,
    this.isDestructive = false,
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
  final Widget? trailing;
  final bool showChevron;
  final VoidCallback? onTap;

  /// false: Zeile blass, nicht tippbar und für VoiceOver deaktiviert, etwa
  /// „Jetzt synchronisieren“ ohne Verbindung. Den Grund erklärt `subtitle`.
  final bool enabled;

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
    final tap = enabled ? onTap : null;
    final titleColor = !enabled
        ? colors.placeholderText
        : isDestructive
        ? colors.destructive
        : colors.primaryText;
    final iconColor = !enabled
        ? colors.placeholderText
        : isDestructive
        ? colors.destructive
        : colors.accent;
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: GainerSpacing.m,
          vertical: 11,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) => Row(
            children: [
              if (leadingIcon case final icon?) ...[
                _LeadingIcon(
                  icon: icon,
                  background: leadingIconBackground,
                  color: iconColor,
                  onBackground: enabled
                      ? colors.onAccent
                      : colors.placeholderText,
                ),
                const SizedBox(width: GainerSpacing.s),
              ],
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GainerTypography.body.copyWith(color: titleColor),
                    ),
                    if (subtitle case final text?)
                      Text(
                        text,
                        style: GainerTypography.label.copyWith(
                          color: colors.secondaryText,
                        ),
                      ),
                  ],
                ),
              ),
              if (value case final text?)
                ConstrainedBox(
                  // Long values wrap instead of overflowing the row.
                  constraints: BoxConstraints(
                    maxWidth: constraints.maxWidth * 0.6,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.only(left: GainerSpacing.xs),
                    child: Text(
                      text,
                      textAlign: TextAlign.end,
                      style: GainerTypography.value.copyWith(
                        color: colors.secondaryText,
                      ),
                    ),
                  ),
                ),
              if (trailing case final widget?)
                Padding(
                  padding: const EdgeInsets.only(left: GainerSpacing.xs),
                  child: widget,
                ),
              if (selected == true)
                Padding(
                  padding: const EdgeInsets.only(left: GainerSpacing.xs),
                  child: Icon(
                    CupertinoIcons.checkmark_alt,
                    size: 20,
                    color: enabled ? colors.accent : colors.placeholderText,
                  ),
                ),
              if (showChevron)
                Padding(
                  padding: const EdgeInsets.only(left: GainerSpacing.xs),
                  child: Icon(
                    CupertinoIcons.chevron_forward,
                    size: 16,
                    color: colors.secondaryText,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    Widget result;
    if (tap != null) {
      result = GainerPressable(
        onTap: tap,
        onLongPress: onLongPress,
        longPressLabel: longPressLabel,
        selected: selected,
        child: row,
      );
    } else if (onTap != null || !enabled || selected != null) {
      // Button ist nur, was eine Aktion hat; deaktiviert bleibt es ein
      // gedimmter Button. Reine Infozeilen werden nie zum Button.
      result = Semantics(
        container: true,
        button: onTap != null ? true : null,
        enabled: enabled ? null : false,
        selected: selected,
        child: row,
      );
    } else {
      result = row;
    }
    // Ein Switch ohne eigene Zeilenaktion wird mit dem Titel ein Element;
    // hat die Zeile selbst eine Aktion, bleiben beide getrennt bedienbar.
    if (trailing != null && onTap == null) {
      result = MergeSemantics(child: result);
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
      return Icon(icon, size: 22, color: color);
    }
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: tile,
        borderRadius: BorderRadius.circular(8),
      ),
      alignment: Alignment.center,
      child: Icon(icon, size: 16, color: onBackground),
    );
  }
}
