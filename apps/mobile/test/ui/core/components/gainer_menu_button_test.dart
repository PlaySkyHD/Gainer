import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';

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

    testWidgets('ruhige Variante ohne Fläche für Karten-Köpfe', (tester) async {
      await tester.pumpWidget(sections([], plain: true));
      final buttonFinder = find.descendant(
        of: find.byType(GainerMenuButton),
        matching: find.byType(CupertinoButton),
      );
      expect(tester.widget<CupertinoButton>(buttonFinder).color, isNull);
      // Die Trefferfläche bleibt 44 pt.
      final size = tester.getSize(buttonFinder);
      expect(size.width, greaterThanOrEqualTo(44));
      expect(size.height, greaterThanOrEqualTo(44));
      await tester.tap(find.bySemanticsLabel('Tagesaktionen'));
      await tester.pumpAndSettle();
      expect(find.text('Pull'), findsOneWidget);
    });
  });
}
