import 'package:flutter/cupertino.dart';

import '../theme.dart';
import 'gainer_toolbar_button.dart';

/// Eintrag eines Pull-down-Menüs.
@immutable
class GainerMenuItem {
  const GainerMenuItem({
    required this.label,
    required this.onPressed,
    this.icon,
    this.subtitle,
    this.destructive = false,
    this.key,
  });

  final String label;
  final IconData? icon;
  final String? subtitle;

  /// `null` zeigt den Eintrag deaktiviert; [subtitle] erklärt dann den Grund.
  final VoidCallback? onPressed;

  /// Rot und immer am Ende, durch einen Trenner abgesetzt.
  final bool destructive;
  final Key? key;
}

/// Runder Toolbar-Knopf („…“, „+“), der ein iOS-Pull-down-Menü direkt am
/// Knopf öffnet, statt eines Sheets. Destruktive Einträge stehen rot am Ende.
class GainerMenuButton extends StatelessWidget {
  const GainerMenuButton({
    required this.icon,
    required this.semanticLabel,
    required this.items,
    this.buttonKey,
    super.key,
  });

  final IconData icon;
  final String semanticLabel;
  final List<GainerMenuItem> items;

  /// Schlüssel des Knopfs, etwa für Tests.
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final regular = [
      for (final item in items)
        if (!item.destructive) item,
    ];
    final destructive = [
      for (final item in items)
        if (item.destructive) item,
    ];
    Widget entry(GainerMenuItem item) => CupertinoMenuItem(
      key: item.key,
      onPressed: item.onPressed,
      isDestructiveAction: item.destructive,
      subtitle: item.subtitle == null ? null : Text(item.subtitle!),
      trailing: item.icon == null
          ? null
          : Icon(
              item.icon,
              color: item.destructive ? colors.destructive : null,
            ),
      child: Text(item.label),
    );
    return CupertinoMenuAnchor(
      menuChildren: [
        for (final item in regular) entry(item),
        if (regular.isNotEmpty && destructive.isNotEmpty)
          const CupertinoMenuDivider(),
        for (final item in destructive) entry(item),
      ],
      builder: (context, controller, _) => GainerToolbarButton(
        key: buttonKey,
        icon: icon,
        semanticLabel: semanticLabel,
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
      ),
    );
  }
}
