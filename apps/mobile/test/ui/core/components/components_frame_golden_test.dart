/// Goldens der Graphit-Bausteine aus Paket b1 (Spec 6.2 und 6.3): Flächen,
/// Navigation und Auswahl in Hell, Dunkel, Hell HC, Dunkel HC und bei
/// Textgröße 2,0. Die Testschrift zeichnet Zeichen als Blöcke; lesbare
/// Vorschau: `tool/preview_goldens.sh test/ui/core/components`.
library;

import 'package:flutter/cupertino.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import 'component_harness.dart';

const _wide = Size(390, 520);
const _short = Size(390, 300);

Widget _column(List<Widget> children) => SingleChildScrollView(
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (index, child) in children.indexed) ...[
        if (index > 0) const SizedBox(height: GainerSpacing.s),
        child,
      ],
    ],
  ),
);

void main() {
  // Pflichtfall: „Größe“ steht als „GRÖSSE“.
  expectGraphitGoldenVariants(
    'graphit_kennung',
    () => _column(const [
      GainerKennung('Größe'),
      GainerKennung('Heute · Training'),
      GainerKennung('Satz 3 von 3'),
      GainerSectionHeader(title: 'Frühstück', trailing: '380 kcal'),
      GainerSectionHeader(title: 'Training & Gesundheit'),
    ]),
    size: _short,
  );

  expectGraphitGoldenVariants(
    'graphit_panel',
    () => _column([
      GainerCard(
        header: GainerPanelHeader(
          kennung: 'Heute · Training',
          trailing: GainerMenuButton(
            icon: CupertinoIcons.ellipsis,
            semanticLabel: 'Tagesaktionen',
            plain: true,
            items: [GainerMenuItem(label: 'Verschieben', onPressed: () {})],
          ),
        ),
        child: const Text('Ganzkörper A'),
      ),
      GainerGroupedSection(
        header: 'Daten & Sync',
        footer: 'Änderungen werden mit deinem Konto abgeglichen.',
        children: [
          GainerListRow(
            title: 'Sync',
            leadingIcon: CupertinoIcons.arrow_2_circlepath,
            value: 'Aktiv',
            showChevron: true,
            onTap: () {},
          ),
          GainerListRow(
            title: 'Apple Health',
            leadingIcon: CupertinoIcons.heart,
            showChevron: true,
            onTap: () {},
          ),
          GainerListRow(title: 'Kilogramm', selected: true, onTap: () {}),
        ],
      ),
    ]),
    size: _wide,
  );

  expectGraphitGoldenVariants(
    'graphit_list_row_states',
    () => _column([
      GainerGroupedSection(
        children: [
          GainerListRow(
            title: 'Ab heute starten',
            isAction: true,
            onTap: () {},
          ),
          GainerListRow(
            title: 'Zu Bett',
            value: '23:00',
            expanded: false,
            onTap: () {},
          ),
          GainerListRow(
            title: 'Aufgestanden',
            value: '6:45',
            expanded: true,
            onTap: () {},
          ),
          GainerListRow(
            title: 'Abmelden',
            leadingIcon: CupertinoIcons.square_arrow_right,
            isDestructive: true,
            onTap: () {},
          ),
          const GainerListRow(
            title: 'Jetzt synchronisieren',
            subtitle: 'Ohne Verbindung nicht möglich',
            enabled: false,
          ),
        ],
      ),
    ]),
    size: _wide,
  );

  expectGraphitGoldenVariants(
    'graphit_text_action',
    () => _column([
      GainerTextAction(
        label: 'Satz hinzufügen',
        glyph: CupertinoIcons.plus,
        onPressed: () {},
      ),
      Row(
        children: [
          Flexible(
            child: GainerTextAction(
              label: 'Alle anzeigen',
              chevron: true,
              onPressed: () {},
            ),
          ),
        ],
      ),
      const GainerTextAction(label: 'Stufe', glyph: CupertinoIcons.plus),
    ]),
    size: _short,
  );

  // Pflichtfall: Chip gewählt und frei.
  expectGraphitGoldenVariants(
    'graphit_choice_chip',
    () => _column([
      Wrap(
        spacing: GainerSpacing.xs,
        runSpacing: GainerSpacing.xs,
        children: [
          GainerChoiceChip(
            label: 'Heute',
            selected: true,
            expand: false,
            onTap: () {},
          ),
          GainerChoiceChip(
            label: 'Gestern',
            selected: false,
            expand: false,
            onTap: () {},
          ),
          GainerChoiceChip(
            label: 'Anderer Tag',
            leadingIcon: CupertinoIcons.calendar,
            selected: false,
            expand: false,
            onTap: () {},
          ),
          const GainerChoiceChip(
            label: 'Gesperrt',
            selected: false,
            expand: false,
            onTap: null,
          ),
        ],
      ),
      GainerDurationPicker(
        value: const Duration(minutes: 2),
        presets: const [
          Duration(minutes: 1),
          Duration(minutes: 2),
          Duration(minutes: 3),
        ],
        onChanged: (_) {},
      ),
    ]),
    size: _short,
  );

  // Pflichtfall: Schalter an und aus.
  expectGraphitGoldenVariants(
    'graphit_switch',
    () => _column([
      GainerGroupedSection(
        children: [
          GainerListRow(
            title: 'Erinnerungen',
            trailing: GainerSwitch(value: true, onChanged: (_) {}),
          ),
          GainerListRow(
            title: 'Aufwärmsätze',
            trailing: GainerSwitch(value: false, onChanged: (_) {}),
          ),
          const GainerListRow(
            title: 'Gesperrt',
            trailing: GainerSwitch(value: true, onChanged: null),
          ),
        ],
      ),
    ]),
    size: _short,
  );

  // Pflichtfall: Segment hell HC mit freien Labels in Textfarbe.
  expectGraphitGoldenVariants(
    'graphit_segmented_control',
    () => _column([
      GainerSegmentedControl<int>(
        options: const {0: 'Automatisch', 1: 'Hell', 2: 'Dunkel'},
        value: 0,
        onChanged: (_) {},
      ),
      GainerSegmentedControl<int>(
        options: const {0: 'Tagebuch', 1: 'Pläne'},
        value: null,
        onChanged: (_) {},
      ),
    ]),
    size: _short,
  );

  // Pflichtfall: Tableiste mit gewähltem Tab.
  expectGraphitGoldenVariants(
    'graphit_tab_bar',
    () => Align(
      alignment: Alignment.bottomCenter,
      child: GainerFloatingTabBar(
        items: const [
          GainerTabItem(
            label: 'Übersicht',
            icon: CupertinoIcons.square_grid_2x2,
          ),
          GainerTabItem(label: 'Training', icon: CupertinoIcons.flame),
          GainerTabItem(label: 'Ernährung', icon: CupertinoIcons.cart),
          GainerTabItem(label: 'Körper', icon: CupertinoIcons.person),
          GainerTabItem(label: 'Mehr', icon: CupertinoIcons.ellipsis),
        ],
        currentIndex: 1,
        onTap: (_) {},
      ),
    ),
    size: const Size(390, 140),
  );

  // Pflichtfall: Kalender mit heute, gewählt und beidem.
  expectGraphitGoldenVariants(
    'graphit_calendar',
    () => _column([
      GainerCalendar(
        value: DateTime(2026, 12, 9),
        today: DateTime(2026, 12, 1),
        onChanged: (_) {},
      ),
      GainerCalendar(
        value: DateTime(2026, 12, 1),
        today: DateTime(2026, 12, 1),
        onChanged: (_) {},
      ),
    ]),
    size: const Size(390, 760),
  );

  expectGraphitGoldenVariants(
    'graphit_tool_keys',
    () => _column([
      Row(
        children: [
          GainerToolbarButton(
            icon: CupertinoIcons.xmark,
            semanticLabel: 'Schließen',
            onPressed: () {},
          ),
          const SizedBox(width: GainerSpacing.xs),
          GainerToolbarButton(
            icon: CupertinoIcons.ellipsis,
            semanticLabel: 'Mehr',
            compact: true,
            onPressed: () {},
          ),
          const SizedBox(width: GainerSpacing.xs),
          GainerToolbarGroup(
            actions: [
              GainerToolbarAction(
                icon: CupertinoIcons.timer,
                semanticLabel: 'Pausentimer',
                onPressed: () {},
              ),
              GainerToolbarAction(
                icon: CupertinoIcons.ellipsis,
                semanticLabel: 'Mehr',
                onPressed: () {},
              ),
            ],
          ),
          const SizedBox(width: GainerSpacing.xs),
          const GainerToolbarButton(
            icon: CupertinoIcons.add,
            semanticLabel: 'Hinzufügen',
            onPressed: null,
          ),
        ],
      ),
      Row(
        children: [
          GainerDayNavigator(
            label: 'Heute',
            onPrevious: () {},
            onNext: () {},
            onPick: () {},
          ),
        ],
      ),
    ]),
    size: _short,
  );

  expectGraphitGoldenVariants(
    'graphit_sheet_frame',
    () => Align(
      alignment: Alignment.bottomCenter,
      child: GainerSheetFrame(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GainerSheetHeader(
              title: 'Check-in',
              trailing: GainerPillButton(label: 'Sichern', onPressed: () {}),
            ),
            const SizedBox(height: 120),
          ],
        ),
      ),
    ),
    size: _short,
  );

  expectGraphitGoldenVariants(
    'graphit_sheet_window',
    () => const Align(
      alignment: Alignment.bottomCenter,
      child: GainerSheetFrame(
        surface: GainerSheetSurface.window,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GainerSheetHeader(title: 'Pause'),
            SizedBox(height: 120),
          ],
        ),
      ),
    ),
    size: _short,
  );

  expectGraphitGoldenVariants(
    'graphit_time_picker',
    () => SingleChildScrollView(
      child: GainerTimeOfDayPicker(
        minuteOfDay: 23 * 60,
        minuteStep: 5,
        onChanged: (_) {},
      ),
    ),
    size: _wide,
  );

  expectGraphitGoldenVariants(
    'graphit_action_sheet',
    () => const GainerActionSheet<String>(
      title: 'Bankdrücken',
      quickActions: [
        GainerSheetAction(
          label: 'Verschieben',
          icon: CupertinoIcons.arrow_up_arrow_down,
          value: 'move',
        ),
        GainerSheetAction(
          label: 'Ersetzen',
          icon: CupertinoIcons.arrow_2_squarepath,
          value: 'replace',
        ),
        GainerSheetAction(
          label: 'Löschen',
          icon: CupertinoIcons.trash,
          value: 'delete',
          destructive: true,
        ),
      ],
      groups: [
        [
          GainerSheetAction(
            label: 'Notiz',
            icon: CupertinoIcons.text_bubble,
            value: 'note',
          ),
        ],
      ],
    ),
    size: _wide,
  );

  expectGraphitGoldenVariants(
    'graphit_stacked_dialog',
    () => const GainerStackedDialog<String>(
      title: 'Training beenden?',
      message: '2 Sätze ohne Werte',
      actions: [
        GainerDialogAction(label: 'Beenden', value: 'end', isDefault: true),
        GainerDialogAction(
          label: 'Ohne Werte beenden',
          value: 'finish',
          destructive: true,
        ),
        GainerDialogAction(
          label: 'Weitertrainieren',
          value: 'back',
          isCancel: true,
        ),
      ],
    ),
    size: _wide,
  );

  expectGraphitGoldenVariants(
    'graphit_scaffold',
    () => GainerScaffold(
      title: 'Übersicht',
      eyebrow: 'Di · 1. Dezember',
      collapsedTitle: false,
      trailing: [
        GainerToolbarButton(
          icon: CupertinoIcons.list_bullet,
          semanticLabel: 'Trainingsrhythmus',
          onPressed: () {},
        ),
      ],
      children: const [GainerCard(child: Text('Inhalt'))],
    ),
    size: const Size(390, 400),
  );
}
