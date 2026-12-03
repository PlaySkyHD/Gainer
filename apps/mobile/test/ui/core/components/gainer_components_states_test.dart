import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import '../kennung_finder.dart';
import 'component_harness.dart';

/// Fläche und Kante eines Panels.
({BoxDecoration face, BoxDecoration edge}) _panel(
  WidgetTester tester,
  Finder of,
) {
  final box = tester.widget<Container>(
    find.descendant(of: of, matching: find.byType(Container)).first,
  );
  return (
    face: box.decoration! as BoxDecoration,
    edge: box.foregroundDecoration! as BoxDecoration,
  );
}

void main() {
  testWidgets('Ladezustand deaktiviert den Button und zeigt einen Spinner', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(
      componentHarness(
        child: GainerPillButton(
          label: 'Speichern',
          isLoading: true,
          onPressed: () => taps++,
        ),
      ),
    );
    await tester.pump();

    final button = tester.widget<CupertinoButton>(find.byType(CupertinoButton));
    expect(button.onPressed, isNull);
    expect(find.byType(CupertinoActivityIndicator), findsOneWidget);
    expect(find.bySemanticsLabel('Speichern, lädt'), findsOneWidget);
    await tester.tap(find.byType(CupertinoButton), warnIfMissed: false);
    expect(taps, 0);
    semantics.dispose();
  });

  testWidgets('VoiceOver liest das Label eines bereiten Buttons', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(
      componentHarness(
        child: GainerPillButton(
          label: 'Speichern',
          icon: CupertinoIcons.checkmark,
          onPressed: () => taps++,
        ),
      ),
    );
    await tester.pump();

    expect(find.bySemanticsLabel('Speichern'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Speichern'));
    expect(taps, 1);
    semantics.dispose();
  });

  testWidgets('Ladezustand behält die Größe des Buttons', (tester) async {
    Future<Size> sizeOf({required bool loading}) async {
      await tester.pumpWidget(
        componentHarness(
          child: GainerPillButton(
            label: 'Speichern',
            icon: CupertinoIcons.checkmark,
            isLoading: loading,
            onPressed: () {},
          ),
        ),
      );
      await tester.pump();
      return tester.getSize(find.byType(CupertinoButton));
    }

    final idle = await sizeOf(loading: false);
    final loading = await sizeOf(loading: true);
    expect(loading, idle);
  });

  testWidgets('Icon steht vor dem Label', (tester) async {
    await tester.pumpWidget(
      componentHarness(
        child: const GainerPillButton(
          label: 'Hinzufügen',
          icon: CupertinoIcons.add,
          onPressed: null,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final icon = tester.getCenter(find.byIcon(CupertinoIcons.add));
    final text = tester.getCenter(find.text('Hinzufügen'));
    expect(icon.dx, lessThan(text.dx));
  });

  testWidgets('Untertitel und trailing erscheinen in der Zeile', (
    tester,
  ) async {
    var toggled = false;
    await tester.pumpWidget(
      componentHarness(
        child: GainerListRow(
          title: 'Konto',
          subtitle: 'Aktiv',
          leadingIcon: CupertinoIcons.person_2,
          trailing: GainerSwitch(
            value: toggled,
            onChanged: (value) => toggled = value,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Konto'), findsOneWidget);
    expect(find.text('Aktiv'), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.person_2), findsOneWidget);
    expect(find.byType(CupertinoSwitch), findsOneWidget);
  });

  testWidgets('langer Wert bleibt auf 60 Prozent begrenzt', (tester) async {
    const long =
        'Ein sehr langer Wert, der umbrechen muss statt die Zeile zu sprengen';
    await tester.pumpWidget(
      componentHarness(
        child: const GainerListRow(title: 'Titel', value: long),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final rowWidth = tester.getSize(find.byType(GainerListRow)).width;
    expect(
      tester.getSize(find.text(long)).width,
      lessThanOrEqualTo(rowWidth * 0.6),
    );
  });

  group('Panel', () {
    testWidgets('Panelfläche mit 1-px-Kante, Radius 12, ohne Schatten', (
      tester,
    ) async {
      await tester.pumpWidget(
        componentHarness(child: const GainerCard(child: Text('Inhalt'))),
      );
      final colors = GainerColors.light;
      final panel = _panel(tester, find.byType(GainerCard));
      expect(panel.face.color, colors.surface);
      expect(panel.face.boxShadow, isNull);
      expect(panel.face.borderRadius, BorderRadius.circular(GainerRadii.panel));
      final edge = panel.edge.border! as Border;
      expect(edge.top.color, colors.edge);
      expect(edge.top.width, 1);
      expect(
        tester.getTopLeft(find.text('Inhalt')) -
            tester.getTopLeft(find.byType(GainerCard)),
        Offset(GainerSpacing.panelPadding.left, GainerSpacing.panelPadding.top),
      );
    });

    testWidgets('Kopf mit Kennung und Werkzeugtaste rechts', (tester) async {
      await tester.pumpWidget(
        componentHarness(
          child: GainerCard(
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
        ),
      );
      expect(findKennung('Heute · Training'), findsOneWidget);
      final kennung = tester.getRect(find.text('HEUTE · TRAINING'));
      final menu = tester.getRect(find.bySemanticsLabel('Tagesaktionen'));
      expect(menu.left, greaterThan(kennung.right));
      expect(
        tester.getTopLeft(find.text('Ganzkörper A')).dy,
        greaterThan(menu.bottom - 8),
      );
    });

    testWidgets('Gruppe: Kopf als Sans-Titel, Haarlinien in voller Breite, '
        'Fußnote in footnote', (tester) async {
      await tester.pumpWidget(
        componentHarness(
          child: const GainerGroupedSection(
            header: 'Verbindung',
            footer: 'Änderungen werden abgeglichen.',
            children: [
              GainerListRow(title: 'Server'),
              GainerListRow(title: 'Konto'),
            ],
          ),
        ),
      );
      final colors = GainerColors.light;
      expect(findKennung('Verbindung'), findsOneWidget);
      final panel = _panel(tester, find.byType(GainerGroupedSection));
      expect((panel.edge.border! as Border).top.color, colors.edge);
      final line = tester.widget<Container>(
        find.byWidgetPredicate(
          (widget) => widget is Container && widget.color == colors.separator,
        ),
      );
      expect(line.margin, isNull);
      final footer = tester.widget<Text>(
        find.text('Änderungen werden abgeglichen.'),
      );
      expect(footer.style?.fontSize, GainerTypography.footnote.fontSize);
      expect(footer.style?.color, colors.secondaryText);
      // Der Titel steht auf der Flucht der Zeilentitel (R5 D.3).
      expect(
        tester.widget<Text>(find.text('Verbindung')).style?.fontSize,
        GainerTypography.headline.fontSize,
      );
      expect(
        tester.getTopLeft(find.text('Verbindung')).dx,
        tester.getTopLeft(find.text('Server')).dx,
      );
    });
  });

  group('Listenzeile', () {
    testWidgets('52 hoch, Symbol 22 pt in Textfarbe ohne Kachel, Chevron in '
        'Steuerfarbe', (tester) async {
      await tester.pumpWidget(
        componentHarness(
          child: Align(
            alignment: Alignment.topCenter,
            child: GainerListRow(
              title: 'Apple Health',
              leadingIcon: CupertinoIcons.heart,
              showChevron: true,
              onTap: () {},
            ),
          ),
        ),
      );
      final colors = GainerColors.light;
      expect(tester.getSize(find.byType(GainerListRow)).height, 52);
      final icon = tester.widget<Icon>(find.byIcon(CupertinoIcons.heart));
      expect(icon.size, 22);
      expect(icon.color, colors.accent);
      final chevron = tester.widget<Icon>(
        find.byIcon(CupertinoIcons.chevron_forward),
      );
      expect(chevron.color, colors.control);
    });

    testWidgets('Symbol ohne Kachel in Textfarbe', (tester) async {
      await tester.pumpWidget(
        componentHarness(
          child: const GainerListRow(
            title: 'Strava',
            leadingIcon: CupertinoIcons.flame,
          ),
        ),
      );
      final icon = tester.widget<Icon>(find.byIcon(CupertinoIcons.flame));
      expect(icon.color, GainerColors.light.accent);
      expect(icon.size, 22);
    });

    testWidgets('Aktionszeile ohne Symbol: Aktionsrahmen und Titel 500 '
        '(R5 E #6)', (tester) async {
      await tester.pumpWidget(
        componentHarness(
          child: GainerListRow(
            title: 'Ab heute starten',
            isAction: true,
            onTap: () {},
          ),
        ),
      );
      expect(find.byType(GainerActionGlyph), findsOneWidget);
      final title = tester.widget<Text>(find.text('Ab heute starten'));
      expect(title.style?.fontWeight, FontWeight.w500);
      expect(title.style?.color, GainerColors.light.accent);
    });

    testWidgets('Inhaltszeile prominent: Titel in headline 600 (R5 E #6)', (
      tester,
    ) async {
      await tester.pumpWidget(
        componentHarness(
          child: Column(
            children: [
              GainerListRow(
                title: 'Ganzkörper A',
                subtitle: '6 Übungen',
                prominent: true,
                onTap: () {},
              ),
              GainerListRow(title: 'Haferflocken', onTap: () {}),
            ],
          ),
        ),
      );
      final title = tester.widget<Text>(find.text('Ganzkörper A'));
      expect(title.style?.fontSize, GainerTypography.headline.fontSize);
      expect(title.style?.fontWeight, FontWeight.w600);
      expect(title.style?.color, GainerColors.light.primaryText);
      final plain = tester.widget<Text>(find.text('Haferflocken'));
      expect(plain.style?.fontWeight, GainerTypography.body.fontWeight);
    });

    testWidgets('Aktionszeile mit Symbol: Symbol im Aktionsrahmen', (
      tester,
    ) async {
      await tester.pumpWidget(
        componentHarness(
          child: GainerListRow(
            title: 'Neues Gericht anlegen',
            leadingIcon: CupertinoIcons.add,
            isAction: true,
            onTap: () {},
          ),
        ),
      );
      final glyph = tester.widget<GainerActionGlyph>(
        find.byType(GainerActionGlyph),
      );
      expect(glyph.icon, CupertinoIcons.add);
      // Das Symbol steht nur im Rahmen, nicht zusätzlich frei davor.
      expect(find.byIcon(CupertinoIcons.add), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(GainerActionGlyph),
          matching: find.byIcon(CupertinoIcons.add),
        ),
        findsOneWidget,
      );
    });

    testWidgets('aufklappbar: Chevron dreht sich, offener Wert in Textfarbe '
        '600, VoiceOver meldet den Zustand', (tester) async {
      final semantics = tester.ensureSemantics();
      Widget row({required bool expanded}) => componentHarness(
        child: GainerListRow(
          title: 'Zu Bett',
          value: '23:00',
          expanded: expanded,
          onTap: () {},
        ),
      );
      await tester.pumpWidget(row(expanded: false));
      final colors = GainerColors.light;
      expect(
        tester.widget<Text>(find.text('23:00')).style?.color,
        colors.secondaryText,
      );
      expect(
        tester.widget<AnimatedRotation>(find.byType(AnimatedRotation)).turns,
        0,
      );
      expect(
        tester.getSemantics(find.text('Zu Bett')),
        isSemantics(hasExpandedState: true, isExpanded: false),
      );

      await tester.pumpWidget(row(expanded: true));
      await tester.pumpAndSettle();
      final value = tester.widget<Text>(find.text('23:00')).style!;
      expect(value.color, colors.primaryText);
      expect(value.fontWeight, FontWeight.w600);
      expect(
        tester.widget<AnimatedRotation>(find.byType(AnimatedRotation)).turns,
        0.25,
      );
      expect(
        tester.widget<Icon>(find.byIcon(CupertinoIcons.chevron_forward)).color,
        colors.control,
      );
      expect(
        tester.getSemantics(find.text('Zu Bett')),
        isSemantics(hasExpandedState: true, isExpanded: true),
      );
      semantics.dispose();
    });
  });
}
