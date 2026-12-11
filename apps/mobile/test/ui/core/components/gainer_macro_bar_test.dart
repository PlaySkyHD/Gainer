import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import 'component_harness.dart';

/// Makrobalken mit Farbmarke (R5 D.2).
void main() {
  const protein = GainerMacroValue(
    name: 'Protein',
    value: '105 / 165 g',
    target: 105 / 165,
    remaining: 'noch 60 g',
  );
  const carbs = GainerMacroValue(
    name: 'Kohlenhydrate',
    value: '161 / 260 g',
    target: 161 / 260,
    remaining: 'noch 99 g',
  );
  const fat = GainerMacroValue(
    name: 'Fett',
    value: '87 / 75 g',
    target: 87 / 75,
    exceeded: true,
    remaining: '12 g über Ziel',
  );

  Widget bars() => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      GainerMacroBar(macro: GainerMacro.protein, value: protein),
      SizedBox(height: GainerSpacing.s),
      GainerMacroBar(macro: GainerMacro.carbohydrate, value: carbs),
      SizedBox(height: GainerSpacing.s),
      GainerMacroBar(macro: GainerMacro.fat, value: fat),
    ],
  );

  testWidgets('stacked: Wert auch ohne Ziel unter dem Namen, bündig mit dem '
      'Balken', (tester) async {
    await tester.pumpWidget(
      componentHarness(
        child: const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: GainerMacroBar(
                macro: GainerMacro.protein,
                value: protein,
                stacked: true,
              ),
            ),
            SizedBox(width: GainerSpacing.s),
            Expanded(
              child: GainerMacroBar(
                macro: GainerMacro.carbohydrate,
                value: GainerMacroValue(name: 'Kohlenhydrate', value: '161 g'),
                stacked: true,
              ),
            ),
          ],
        ),
      ),
    );
    for (final (name, value) in [
      ('Protein', '105 / 165 g'),
      ('Kohlenhydrate', '161 g'),
    ]) {
      final nameRect = tester.getRect(find.text(name));
      final valueRect = tester.getRect(find.text(value));
      final bar = tester.getRect(
        find.ancestor(
          of: find.text(name),
          matching: find.byType(GainerMacroBar),
        ),
      );
      expect(
        valueRect.top,
        greaterThanOrEqualTo(nameRect.bottom),
        reason: value,
      );
      expect(valueRect.left, moreOrLessEquals(bar.left), reason: value);
    }
    expect(
      tester.getTopLeft(find.text('161 g')).dy,
      moreOrLessEquals(tester.getTopLeft(find.text('105 / 165 g')).dy),
    );
  });

  testWidgets('über Ziel: Balken über 100 % und Rest als Warnung', (
    tester,
  ) async {
    await tester.pumpWidget(componentHarness(child: bars()));
    final scales = tester
        .widgetList<GainerScale>(find.byType(GainerScale))
        .toList();
    expect(scales.last.progress, greaterThan(1));
    expect(find.widgetWithText(GainerWarningText, '12 g über Ziel'), findsOne);
    expect(find.widgetWithText(GainerWarningText, 'noch 60 g'), findsNothing);
  });

  testWidgets('VoiceOver liest Name, Wert und Rest; die Marke schweigt', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(componentHarness(child: bars()));
    expect(
      find.bySemanticsLabel('Protein, 105 / 165 g, noch 60 g'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Fett, 87 / 75 g, 12 g über Ziel'),
      findsOneWidget,
    );
    semantics.dispose();
  });

  for (final scale in [1.14, 2.0]) {
    testWidgets('kein Überlauf auf 320 pt bei Textgröße $scale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        componentHarness(
          textScale: scale,
          child: SingleChildScrollView(child: bars()),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  }

  expectComponentGolden(
    'gainer_macro_bar',
    () => SingleChildScrollView(child: bars()),
    size: const Size(390, 520),
    overflowCheck: false,
  );
}
