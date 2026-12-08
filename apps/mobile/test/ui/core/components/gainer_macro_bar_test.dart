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

  testWidgets('Kopfzeile: Farbmarke 8 × 8, Name, Wert rechts', (tester) async {
    await tester.pumpWidget(componentHarness(child: bars()));
    const colors = GainerColors.light;
    final dots = tester.widgetList<GainerMacroDot>(find.byType(GainerMacroDot));
    expect(dots.map((dot) => dot.macro), GainerMacro.values);
    for (final (index, dot) in dots.indexed) {
      final finder = find.byWidget(dot);
      expect(tester.getSize(finder), const Size(8, 8));
      final box = tester.widget<Container>(
        find.descendant(of: finder, matching: find.byType(Container)),
      );
      final decoration = box.decoration! as BoxDecoration;
      expect(decoration.color, GainerMacro.values[index].colorIn(colors));
      expect(
        decoration.borderRadius,
        const BorderRadius.all(Radius.circular(2)),
      );
    }
    final name = tester.widget<Text>(find.text('Protein'));
    expect(name.style?.color, colors.secondaryText);
    expect(name.style?.fontSize, GainerTypography.label.fontSize);
    final value = tester.widget<Text>(find.text('105 / 165 g'));
    expect(value.style?.color, colors.primaryText);
    expect(value.style?.fontWeight, FontWeight.w600);
    expect(
      tester.getTopRight(find.text('105 / 165 g')).dx,
      greaterThan(tester.getTopRight(find.text('Protein')).dx),
    );
    // Die Marke steht 6 pt vor dem Namen.
    expect(
      tester.getTopLeft(find.text('Protein')).dx -
          tester.getTopRight(find.byWidget(dots.first)).dx,
      moreOrLessEquals(6),
    );
  });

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

  testWidgets('Balken in der Makrofarbe, über Ziel Warnung', (tester) async {
    await tester.pumpWidget(componentHarness(child: bars()));
    const colors = GainerColors.light;
    final scales = tester
        .widgetList<GainerScale>(find.byType(GainerScale))
        .toList();
    expect(scales.map((s) => s.emphasis).toSet(), {GainerScaleEmphasis.macro});
    expect(scales.map((s) => s.fill), [
      colors.protein,
      colors.carbohydrate,
      colors.fat,
    ]);
    expect(scales.last.progress, greaterThan(1));
    expect(find.widgetWithText(GainerWarningText, '12 g über Ziel'), findsOne);
  });

  testWidgets('Rest: Protein hervorgehoben, sonst Sekundärtext', (
    tester,
  ) async {
    await tester.pumpWidget(componentHarness(child: bars()));
    const colors = GainerColors.light;
    final lead = tester.widget<Text>(find.text('noch 60 g'));
    expect(lead.style?.fontWeight, FontWeight.w600);
    expect(lead.style?.color, colors.primaryText);
    final quiet = tester.widget<Text>(find.text('noch 99 g'));
    expect(quiet.style?.fontWeight, FontWeight.w500);
    expect(quiet.style?.color, colors.secondaryText);
  });

  testWidgets('„Ziel erreicht“ steht auch bei Protein in Sekundärtext', (
    tester,
  ) async {
    await tester.pumpWidget(
      componentHarness(
        child: const GainerMacroBar(
          macro: GainerMacro.protein,
          value: GainerMacroValue(
            name: 'Protein',
            value: '165 / 165 g',
            target: 1,
            remaining: 'Ziel erreicht',
          ),
        ),
      ),
    );
    final text = tester.widget<Text>(find.text('Ziel erreicht'));
    expect(text.style?.color, GainerColors.light.secondaryText);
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

  testWidgets('Farbmarke der Portion: GainerMacroDot', (tester) async {
    await tester.pumpWidget(
      componentHarness(
        world: GainerColorWorlds.mitternacht,
        brightness: Brightness.dark,
        child: const Row(children: [GainerMacroDot(GainerMacro.fat)]),
      ),
    );
    final box = tester.widget<Container>(
      find.descendant(
        of: find.byType(GainerMacroDot),
        matching: find.byType(Container),
      ),
    );
    expect((box.decoration! as BoxDecoration).color, const Color(0xFFE879D9));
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

  expectGraphitGoldenVariants(
    'gainer_macro_bar',
    () => SingleChildScrollView(child: bars()),
    size: const Size(390, 520),
  );
}
