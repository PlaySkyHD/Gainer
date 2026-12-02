import 'package:flutter/cupertino.dart';

import '../theme.dart';
import 'gainer_card.dart';
import 'gainer_pressable.dart';
import 'gainer_sheet.dart';

/// Aktion im Kontext-Sheet. Gewählte Aktionen liefern `value` als Ergebnis.
final class GainerSheetAction<T> {
  const GainerSheetAction({
    required this.label,
    required this.icon,
    required this.value,
    this.destructive = false,
    this.hint,
    this.enabled = true,
  });

  final String label;
  final IconData icon;
  final T value;
  final bool destructive;

  /// Kurzer Hinweis unter dem Titel der Aktion.
  final String? hint;

  /// Deaktivierte Aktionen bleiben sichtbar, lassen sich aber nicht wählen;
  /// [hint] erklärt dann den Grund.
  final bool enabled;
}

/// Zeigt das Sheet; liefert die gewählte Aktion oder null bei Schließen ohne Auswahl.
Future<T?> showGainerActionSheet<T>({
  required BuildContext context,
  required String title,
  List<GainerSheetAction<T>> quickActions = const [],
  List<List<GainerSheetAction<T>>> groups = const [],
}) {
  return showCupertinoModalPopup<T>(
    context: context,
    builder: (_) => GainerActionSheet<T>(
      title: title,
      quickActions: quickActions,
      groups: groups,
    ),
  );
}

/// Kontext-Sheet: Titel mit X, Reihe gleich breiter Kacheln, darunter Gruppen
/// wie Listenzeilen; destruktive Aktionen stehen als rote Zeile am Ende.
class GainerActionSheet<T> extends StatelessWidget {
  const GainerActionSheet({
    required this.title,
    this.quickActions = const [],
    this.groups = const [],
    super.key,
  });

  final String title;
  final List<GainerSheetAction<T>> quickActions;
  final List<List<GainerSheetAction<T>>> groups;

  @override
  Widget build(BuildContext context) {
    // Löschen und andere destruktive Aktionen stehen nie als große Kachel
    // oben, sondern als rote Zeile am Ende, wie in iOS-Menüs.
    final tiles = [
      for (final action in quickActions)
        if (!action.destructive) action,
    ];
    final destructive = [
      for (final action in quickActions)
        if (action.destructive) action,
    ];
    final allGroups = [...groups, if (destructive.isNotEmpty) destructive];
    return GainerSwipeToDismiss(
      child: GainerSheetFrame(
        child: Builder(
          builder: (context) {
            final colors = GainerDesign.colorsOf(context);
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                GainerSpacing.m,
                0,
                GainerSpacing.m,
                GainerSpacing.m,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  GainerSheetHeader(title: title),
                  if (tiles.isNotEmpty) ...[
                    const SizedBox(height: GainerSpacing.xs),
                    Row(
                      children: [
                        for (final action in tiles)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: GainerSpacing.xxs,
                              ),
                              child: _QuickAction<T>(action: action),
                            ),
                          ),
                      ],
                    ),
                  ],
                  for (final group in allGroups) ...[
                    const SizedBox(height: GainerSpacing.s),
                    GainerCard(
                      padding: EdgeInsets.zero,
                      clip: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = 0; i < group.length; i++) ...[
                            // Haarlinien in voller Breite wie in Listen.
                            if (i > 0)
                              Container(height: 0.5, color: colors.separator),
                            _GroupRow<T>(action: group[i]),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _QuickAction<T> extends StatelessWidget {
  const _QuickAction({required this.action});

  final GainerSheetAction<T> action;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final tint = action.destructive ? colors.destructive : colors.accent;
    // Kachel: Feld mit Radius 12, Symbol in Textfarbe, Beschriftung in
    // footnote (Spec 6.2).
    return GainerPressable(
      semanticLabel: action.label,
      effect: GainerPressEffect.scale,
      onTap: () => Navigator.of(context).pop<T>(action.value),
      child: Container(
        key: ValueKey('gainer-action-tile-${action.label}'),
        constraints: const BoxConstraints(minHeight: 72),
        padding: const EdgeInsets.symmetric(
          horizontal: GainerSpacing.xxs,
          vertical: GainerSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: colors.elevatedSurface,
          borderRadius: BorderRadius.circular(GainerRadii.panel),
        ),
        foregroundDecoration: BoxDecoration(
          border: Border.all(color: colors.fieldBorder),
          borderRadius: BorderRadius.circular(GainerRadii.panel),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              action.icon,
              size: GainerDesign.glyph(context, 26),
              color: tint,
            ),
            const SizedBox(height: GainerSpacing.xxs),
            Text(
              action.label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GainerTypography.footnote.copyWith(
                color: action.destructive
                    ? colors.destructive
                    : colors.primaryText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Gruppenzeile wie eine Listenzeile: Symbol vorn in Textfarbe (destruktiv
/// rot), mindestens 52 hoch, deaktiviert blass mit Grund darunter.
class _GroupRow<T> extends StatelessWidget {
  const _GroupRow({required this.action});

  final GainerSheetAction<T> action;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final tint = !action.enabled
        ? colors.disabledText
        : action.destructive
        ? colors.destructive
        : colors.accent;
    return GainerPressable(
      semanticLabel: action.label,
      semanticHint: action.hint,
      onTap: action.enabled
          ? () => Navigator.of(context).pop<T>(action.value)
          : null,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: GainerSpacing.m,
            vertical: 11,
          ),
          child: Row(
            children: [
              Icon(
                action.icon,
                size: GainerDesign.glyph(context, 22),
                color: tint,
              ),
              const SizedBox(width: GainerSpacing.s),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      action.label,
                      style: GainerTypography.body.copyWith(
                        color: !action.enabled
                            ? colors.disabledText
                            : action.destructive
                            ? colors.destructive
                            : colors.primaryText,
                      ),
                    ),
                    if (action.hint case final hint?)
                      Text(
                        hint,
                        style: GainerTypography.label.copyWith(
                          color: colors.secondaryText,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
