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

/// Gruppe eines Pull-down-Menüs, etwa die Aktionen eines Trainings, wenn
/// heute mehrere anstehen. Die Überschrift steht klein über den Einträgen
/// wie bei iOS-Menüs, statt jedem Eintrag ein Präfix („Pull: …“) zu geben.
@immutable
class GainerMenuSection {
  const GainerMenuSection({required this.items, this.title});

  /// Ohne Wert steht die Gruppe nur durch einen Trenner abgesetzt da.
  final String? title;
  final List<GainerMenuItem> items;
}

/// Runder Toolbar-Knopf („…“, „+“), der ein iOS-Pull-down-Menü direkt am
/// Knopf öffnet, statt eines Sheets. Destruktive Einträge stehen rot am Ende.
///
/// Mit [sections] stehen die Einträge in Gruppen, jede mit optionaler
/// Überschrift. [plain] zeigt den Knopf ohne Fläche als Akzentsymbol, etwa
/// im Kopf einer Karte, wo eine graue Kreisfläche lauter wäre als der Titel.
class GainerMenuButton extends StatelessWidget {
  const GainerMenuButton({
    required this.icon,
    required this.semanticLabel,
    this.items = const [],
    this.sections = const [],
    this.plain = false,
    this.buttonKey,
    super.key,
  });

  final IconData icon;
  final String semanticLabel;

  /// Einträge ohne Gruppen; destruktive stehen durch einen Trenner am Ende.
  final List<GainerMenuItem> items;

  /// Einträge in Gruppen, in dieser Reihenfolge; Gruppen ohne Einträge
  /// entfallen. Stehen zusätzlich [items] da, folgen sie danach.
  final List<GainerMenuSection> sections;

  /// Ohne Fläche: nur das Symbol in Akzentfarbe, Trefferfläche 44 pt.
  final bool plain;

  /// Schlüssel des Knopfs, etwa für Tests.
  final Key? buttonKey;

  List<GainerMenuSection> get _resolvedSections => [
    for (final section in sections)
      if (section.items.isNotEmpty) section,
    GainerMenuSection(
      items: [
        for (final item in items)
          if (!item.destructive) item,
      ],
    ),
    GainerMenuSection(
      items: [
        for (final item in items)
          if (item.destructive) item,
      ],
    ),
  ].where((section) => section.items.isNotEmpty).toList();

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final groups = _resolvedSections;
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
        for (final (index, group) in groups.indexed) ...[
          if (index > 0) const CupertinoMenuDivider(),
          if (group.title case final title?) _GainerMenuSectionTitle(title),
          for (final item in group.items) entry(item),
        ],
      ],
      builder: (context, controller, _) {
        void toggle() =>
            controller.isOpen ? controller.close() : controller.open();
        if (!plain) {
          return GainerToolbarButton(
            key: buttonKey,
            icon: icon,
            semanticLabel: semanticLabel,
            onPressed: toggle,
          );
        }
        return Semantics(
          button: true,
          label: semanticLabel,
          excludeSemantics: true,
          child: CupertinoButton(
            key: buttonKey,
            padding: EdgeInsets.zero,
            minimumSize: const Size.square(GainerRadii.iconButtonDiameter),
            onPressed: toggle,
            child: Icon(
              icon,
              size: GainerDesign.glyph(context, 22),
              color: colors.accent,
            ),
          ),
        );
      },
    );
  }
}

/// Überschrift einer Menügruppe: klein und gedämpft wie bei iOS, ohne
/// eigene Trennlinie, damit sie zu den Einträgen darunter gehört.
class _GainerMenuSectionTitle extends StatelessWidget
    implements CupertinoMenuEntry {
  const _GainerMenuSectionTitle(this.title);

  final String title;

  @override
  bool get isDivider => true;

  @override
  bool hasLeading(BuildContext context) => false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          GainerSpacing.m,
          GainerSpacing.s,
          GainerSpacing.m,
          GainerSpacing.xxs,
        ),
        child: Text(
          title,
          style: TextStyle(
            fontSize: 13,
            height: 18 / 13,
            letterSpacing: -0.08,
            fontWeight: FontWeight.w600,
            color: CupertinoColors.secondaryLabel.resolveFrom(context),
          ),
        ),
      ),
    );
  }
}
