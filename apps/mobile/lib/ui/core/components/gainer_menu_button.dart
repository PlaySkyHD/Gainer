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
    this.checked = false,
    this.key,
  });

  final String label;
  final IconData? icon;
  final String? subtitle;

  /// `null` zeigt den Eintrag deaktiviert; [subtitle] erklärt dann den Grund.
  final VoidCallback? onPressed;

  /// Rot und immer am Ende, durch einen Trenner abgesetzt.
  final bool destructive;

  /// Haken vor dem Eintrag wie bei iOS-Auswahlmenüs, etwa für die aktuelle
  /// Wahl; VoiceOver meldet ihn als ausgewählt.
  final bool checked;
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

/// Werkzeugtaste („…“, „+“), die ein iOS-Pull-down-Menü direkt am Knopf
/// öffnet, statt eines Sheets. Destruktive Einträge stehen rot am Ende.
///
/// Mit [sections] stehen die Einträge in Gruppen, jede mit optionaler
/// Überschrift. [plain] zeigt die kompakte Werkzeugtaste (36-pt-Feld in
/// 44 pt Trefferfläche) für den Kopf eines Panels.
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

  /// Kompakte Werkzeugtaste mit 36-pt-Feld für Panel-Köpfe; die
  /// Trefferfläche bleibt 44 pt.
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

  /// Eintrag im Menü: destruktiv mit rotem Symbol.
  Widget _entry(GainerMenuItem item, GainerColors colors) {
    final iconColor = item.destructive ? colors.destructive : null;
    return CupertinoMenuItem(
      key: item.key,
      onPressed: item.onPressed,
      isDestructiveAction: item.destructive,
      subtitle: item.subtitle == null ? null : Text(item.subtitle!),
      leading: item.checked ? const Icon(CupertinoIcons.checkmark) : null,
      trailing: item.icon == null ? null : Icon(item.icon, color: iconColor),
      child: item.checked
          ? Semantics(selected: true, child: Text(item.label))
          : Text(item.label),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final groups = _resolvedSections;
    return CupertinoMenuAnchor(
      menuChildren: [
        for (final (index, group) in groups.indexed) ...[
          if (index > 0) const CupertinoMenuDivider(),
          if (group.title case final title?) _GainerMenuSectionTitle(title),
          for (final item in group.items) _entry(item, colors),
        ],
      ],
      builder: (context, controller, _) {
        void toggle() =>
            controller.isOpen ? controller.close() : controller.open();
        return GainerToolbarButton(
          key: buttonKey,
          icon: icon,
          semanticLabel: semanticLabel,
          compact: plain,
          onPressed: toggle,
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
