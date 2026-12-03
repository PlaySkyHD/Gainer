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
/// Material (Council R4 Nit 7): Jeder Eintrag, jede Überschrift und jeder
/// Gruppenabstand liegt auf deckendem Feld (`elevatedSurface`) mit eigenen
/// Haarlinien, damit eine farbige Fläche darunter (etwa die Limette-Taste)
/// nicht durch die Unschärfe des Menüs scheint. Titel stehen in Textfarbe
/// bzw. `destructive`, Untertitel in Sekundärtext, beides ≥ 4,5:1.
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

  /// Zeilen für Titel und Untertitel: Cupertino kürzt unterhalb seines
  /// Modus für große Schrift (ab etwa 1,65) auf zwei Zeilen; Gainer kürzt
  /// nie und bricht wie dort um.
  static const _maxLines = 100;

  /// Farbe des Titels: Rot für Destruktives, gedämpft ohne Aktion, sonst
  /// Textfarbe. Cupertinos `systemRed` hielte auf hellem Feld nur 2,8:1.
  static Color _titleColor(GainerMenuItem item, GainerColors colors) {
    if (item.onPressed == null) return colors.disabledText;
    if (item.destructive) return colors.destructive;
    return colors.primaryText;
  }

  /// Eintrag im Menü: Symbol in der Farbe des Titels, destruktiv also rot.
  /// Der Untertitel nutzt eine eigene Farbe ohne Mischmodus; eine `color`
  /// ginge gegen Cupertinos `foreground` verloren.
  Widget _entry(GainerMenuItem item, GainerColors colors) {
    final iconColor = _titleColor(item, colors);
    final title = Text(
      item.label,
      maxLines: _maxLines,
      style: TextStyle(color: iconColor),
    );
    final subtitle = item.subtitle;
    return CupertinoMenuItem(
      key: item.key,
      onPressed: item.onPressed,
      isDestructiveAction: item.destructive,
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle,
              maxLines: _maxLines,
              style: TextStyle(
                foreground: Paint()..color = colors.secondaryText,
              ),
            ),
      leading: item.checked ? const Icon(CupertinoIcons.checkmark) : null,
      trailing: item.icon == null ? null : Icon(item.icon, color: iconColor),
      child: item.checked ? Semantics(selected: true, child: title) : title,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    final groups = _resolvedSections;
    return CupertinoMenuAnchor(
      menuChildren: [
        for (final (index, group) in groups.indexed) ...[
          if (index > 0) const _GainerMenuGroupGap(),
          if (group.title case final title?) _GainerMenuSectionTitle(title),
          for (final (row, item) in group.items.indexed)
            _GainerMenuMaterial(
              leading: item.checked,
              hairline: row > 0,
              child: _entry(item, colors),
            ),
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

/// Deckendes Material unter einem Eintrag, mit Haarlinie zum Eintrag
/// davor. Meldet sich als Trenner, damit Cupertino keine eigenen,
/// durchscheinenden Linien zwischen die Einträge setzt.
class _GainerMenuMaterial extends StatelessWidget
    implements CupertinoMenuEntry {
  const _GainerMenuMaterial({
    required this.leading,
    required this.hairline,
    required this.child,
  });

  /// Ob der Eintrag ein führendes Symbol (Haken) trägt.
  final bool leading;

  /// Haarlinie über dem Eintrag (nicht beim ersten einer Gruppe).
  final bool hairline;
  final Widget child;

  @override
  bool get isDivider => true;

  @override
  bool hasLeading(BuildContext context) => leading;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return SizedBox(
      width: double.infinity,
      child: ColoredBox(
        color: colors.elevatedSurface,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (hairline)
              SizedBox(
                height: 1 / MediaQuery.devicePixelRatioOf(context),
                child: ColoredBox(color: colors.separator),
              ),
            child,
          ],
        ),
      ),
    );
  }
}

/// Abstand zwischen Gruppen: 8 pt deckend, eine Stufe dunkler als das
/// Material (wie der Gruppentrenner von iOS).
class _GainerMenuGroupGap extends StatelessWidget
    implements CupertinoMenuEntry {
  const _GainerMenuGroupGap();

  @override
  bool get isDivider => true;

  @override
  bool hasLeading(BuildContext context) => false;

  @override
  Widget build(BuildContext context) {
    final colors = GainerDesign.colorsOf(context);
    return ColoredBox(
      color: Color.alphaBlend(
        colors.pressShade.withValues(alpha: 0.12),
        colors.elevatedSurface,
      ),
      child: const SizedBox(height: GainerSpacing.xs, width: double.infinity),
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
    final colors = GainerDesign.colorsOf(context);
    // Volle Menübreite, sonst bliebe neben der Überschrift Platz frei.
    return SizedBox(
      width: double.infinity,
      child: ColoredBox(
        color: colors.elevatedSurface,
        child: Semantics(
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
                color: colors.secondaryText,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
