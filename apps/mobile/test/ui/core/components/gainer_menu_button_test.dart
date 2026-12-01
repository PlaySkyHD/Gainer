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
}
