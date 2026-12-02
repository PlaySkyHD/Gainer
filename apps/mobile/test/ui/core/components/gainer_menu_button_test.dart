import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import 'component_harness.dart';

Widget _harness(List<String> taps) => CupertinoApp(
  home: CupertinoPageScaffold(
    child: Center(
      child: GainerMenuButton(
        icon: CupertinoIcons.ellipsis,
        semanticLabel: 'Mehr',
        items: [
          GainerMenuItem(label: 'Teilen', onPressed: () => taps.add('Teilen')),
          GainerMenuItem(
            label: 'Löschen',
            destructive: true,
            onPressed: () => taps.add('Löschen'),
          ),
        ],
      ),
    ),
  ),
);

void main() {
  testWidgets('öffnet am Knopf ein Menü und löst den Eintrag aus', (
    tester,
  ) async {
    final taps = <String>[];
    await tester.pumpWidget(_harness(taps));
    await tester.tap(find.bySemanticsLabel('Mehr'));
    await tester.pumpAndSettle();
    expect(find.text('Teilen'), findsOneWidget);
    expect(find.text('Löschen'), findsOneWidget);
    await tester.tap(find.text('Teilen'));
    await tester.pumpAndSettle();
    expect(taps, ['Teilen']);
    expect(find.text('Löschen'), findsNothing);
  });

  testWidgets('übersteht eine Größenänderung des Fensters', (tester) async {
    await tester.pumpWidget(_harness([]));
    tester.view.physicalSize = const Size(900, 1600);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(1179, 2556);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.bySemanticsLabel('Mehr'));
    await tester.pumpAndSettle();
    expect(find.text('Teilen'), findsOneWidget);
  });

  group('Abschnitte', () {
    Widget sections(List<String> taps, {bool plain = false}) => CupertinoApp(
      home: CupertinoPageScaffold(
        child: Center(
          child: GainerMenuButton(
            icon: CupertinoIcons.ellipsis,
            semanticLabel: 'Tagesaktionen',
            plain: plain,
            sections: [
              GainerMenuSection(
                title: 'Pull',
                items: [
                  GainerMenuItem(
                    label: 'Überspringen',
                    onPressed: () => taps.add('Pull'),
                  ),
                ],
              ),
              GainerMenuSection(
                title: 'Push',
                items: [
                  GainerMenuItem(
                    label: 'Überspringen',
                    onPressed: () => taps.add('Push'),
                  ),
                  GainerMenuItem(label: 'Aufheben', onPressed: () {}),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    testWidgets('zeigen ihre Überschrift statt eines Präfixes', (tester) async {
      final semantics = tester.ensureSemantics();
      final taps = <String>[];
      await tester.pumpWidget(sections(taps));
      await tester.tap(find.bySemanticsLabel('Tagesaktionen'));
      await tester.pumpAndSettle();

      expect(find.text('Pull'), findsOneWidget);
      expect(find.text('Push'), findsOneWidget);
      // Überschriften sind keine Einträge.
      expect(find.byType(CupertinoMenuItem), findsNWidgets(3));
      expect(find.text('Überspringen'), findsNWidgets(2));
      expect(
        tester.getSemantics(find.text('Push')),
        isSemantics(isHeader: true, label: 'Push'),
      );
      // Die Überschrift steht über ihren Einträgen.
      final push = tester.getRect(find.text('Push'));
      final pushSkip = tester.getRect(find.text('Überspringen').last);
      expect(push.bottom, lessThanOrEqualTo(pushSkip.top));

      await tester.tap(find.text('Überspringen').last);
      await tester.pumpAndSettle();
      expect(taps, ['Push']);
      semantics.dispose();
    });

    testWidgets('kompakte Werkzeugtaste für Panel-Köpfe: 36 pt Feld in '
        '44 pt Trefferfläche', (tester) async {
      await tester.pumpWidget(sections([], plain: true));
      final buttonFinder = find.descendant(
        of: find.byType(GainerMenuButton),
        matching: find.byType(CupertinoButton),
      );
      // Die Trefferfläche bleibt 44 pt.
      final size = tester.getSize(buttonFinder);
      expect(size.width, greaterThanOrEqualTo(44));
      expect(size.height, greaterThanOrEqualTo(44));
      final face = find.descendant(
        of: buttonFinder,
        matching: find.byKey(const ValueKey('gainer-tool-key-face')),
      );
      expect(tester.getSize(face), const Size.square(GainerSizes.headerKey));
      final decoration =
          tester.widget<Container>(face).decoration! as BoxDecoration;
      expect(decoration.color, GainerColors.light.elevatedSurface);
      expect(
        decoration.borderRadius,
        BorderRadius.circular(GainerRadii.headerKey),
      );
      await tester.tap(find.bySemanticsLabel('Tagesaktionen'));
      await tester.pumpAndSettle();
      expect(find.text('Pull'), findsOneWidget);
    });
  });

  group('Werkzeugtasten', () {
    BoxDecoration face(WidgetTester tester, Finder of) =>
        tester
                .widget<Container>(
                  find.descendant(
                    of: of,
                    matching: find.byKey(
                      const ValueKey('gainer-tool-key-face'),
                    ),
                  ),
                )
                .decoration!
            as BoxDecoration;

    testWidgets('44 × 44, Radius 12, Feld, Symbol in Textfarbe', (
      tester,
    ) async {
      await tester.pumpWidget(
        componentHarness(
          child: Align(
            alignment: Alignment.topLeft,
            child: GainerToolbarButton(
              icon: CupertinoIcons.xmark,
              semanticLabel: 'Schließen',
              onPressed: () {},
            ),
          ),
        ),
      );
      final colors = GainerColors.light;
      final button = find.byType(GainerToolbarButton);
      expect(tester.getSize(button), const Size.square(GainerSizes.toolKey));
      final decoration = face(tester, button);
      expect(decoration.color, colors.elevatedSurface);
      expect(
        decoration.borderRadius,
        BorderRadius.circular(GainerRadii.toolKey),
      );
      expect(decoration.shape, BoxShape.rectangle);
      expect(
        tester.widget<Icon>(find.byIcon(CupertinoIcons.xmark)).color,
        colors.accent,
      );
    });

    testWidgets('mit „Kontrast erhöhen“ trägt das Feld seine Kontur', (
      tester,
    ) async {
      await tester.pumpWidget(
        componentHarness(
          highContrast: true,
          child: Align(
            alignment: Alignment.topLeft,
            child: GainerToolbarButton(
              icon: CupertinoIcons.xmark,
              semanticLabel: 'Schließen',
              onPressed: () {},
            ),
          ),
        ),
      );
      final container = tester.widget<Container>(
        find.byKey(const ValueKey('gainer-tool-key-face')),
      );
      final border =
          (container.foregroundDecoration! as BoxDecoration).border! as Border;
      expect(border.top.color, GainerColors.lightHighContrast.fieldBorder);
    });

    testWidgets('Gruppe: ein Feld mit Radius 12 und Haarlinie dazwischen', (
      tester,
    ) async {
      await tester.pumpWidget(
        componentHarness(
          child: Align(
            alignment: Alignment.topLeft,
            child: GainerToolbarGroup(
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
          ),
        ),
      );
      final colors = GainerColors.light;
      final group = find.byType(GainerToolbarGroup);
      final decoration = face(tester, group);
      expect(decoration.color, colors.elevatedSurface);
      expect(
        decoration.borderRadius,
        BorderRadius.circular(GainerRadii.toolKey),
      );
      expect(tester.getSize(group).height, GainerSizes.toolKey);
      expect(
        find.descendant(
          of: group,
          matching: find.byWidgetPredicate(
            (widget) => widget is Container && widget.color == colors.separator,
          ),
        ),
        findsOneWidget,
      );
    });
  });
}
