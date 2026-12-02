import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/components/gainer_readout.dart';
import 'package:gainer_mobile/ui/core/components/gainer_scale.dart';
import 'package:gainer_mobile/ui/core/components/gainer_signal_surface.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import '../real_fonts.dart';
import 'display_harness.dart';

const _macros = [
  GainerMacroValue(
    name: 'Protein',
    value: '105 / 165 g',
    target: 105 / 165,
    remaining: 'noch 60 g',
  ),
  GainerMacroValue(
    name: 'Kohlenhydrate',
    value: '161 / 260 g',
    target: 161 / 260,
    remaining: 'noch 99 g',
  ),
  GainerMacroValue(
    name: 'Fett',
    value: '87 / 75 g',
    target: 87 / 75,
    exceeded: true,
    remaining: '12 g über Ziel',
  ),
];

Widget _summary({
  bool exceeded = false,
  bool withTarget = true,
  String? secondary,
}) => GainerNutritionSummary(
  ringKey: const ValueKey('ring'),
  centreKey: const ValueKey('centre'),
  eaten: exceeded ? '2.712' : '1.264',
  target: withTarget ? '2.400' : null,
  remaining: withTarget ? (exceeded ? '312' : '1.136') : null,
  exceeded: exceeded,
  progress: exceeded ? 1.13 : 0.527,
  macros: _macros,
  secondary: secondary,
);

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  double width = 390,
  double textScale = 1,
}) async {
  tester.view.physicalSize = Size(width, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    displayHarness(
      textScale: textScale,
      // Seitenrand 16 und Panel-Innenabstand 16 wie in der App.
      padding: const EdgeInsets.all(32),
      child: SingleChildScrollView(child: child),
    ),
  );
  await tester.pumpAndSettle();
}

Iterable<GainerScale> _scales(WidgetTester tester, GainerScaleEmphasis e) =>
    tester
        .widgetList<GainerScale>(find.byType(GainerScale))
        .where((scale) => scale.emphasis == e);

void _expectNothingCut(WidgetTester tester) {
  expect(tester.takeException(), isNull);
  for (final element in find.byType(RichText).evaluate()) {
    final paragraph = element.renderObject! as RenderParagraph;
    expect(
      paragraph.didExceedMaxLines,
      isFalse,
      reason: 'abgeschnitten: ${paragraph.text.toPlainText()}',
    );
  }
}

void main() {
  final colors = GainerColors.light;

  testWidgets('mit Ziel: Leitzahl übrig, gegessen und Ziel, Leitskala, '
      'Makros einfarbig', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, _summary(secondary: 'Ballaststoffe nicht erfasst'));

    final lead = tester.widget<GainerReadout>(
      find.byKey(const ValueKey('centre')),
    );
    expect(lead.value, '1.136');
    expect(lead.unit, 'kcal');
    expect(lead.size, GainerReadoutSize.xl);
    expect(find.text('übrig'), findsOneWidget);
    expect(find.bySemanticsLabel('1.136 Kilokalorien übrig'), findsOneWidget);

    // Rechts: Zahlen in Mono, Wörter in Geist.
    for (final (number, words) in [
      ('1.264', 'kcal gegessen'),
      ('2.400', 'kcal Ziel'),
    ]) {
      final readout = tester.widget<GainerReadout>(
        find.ancestor(
          of: find.text(number),
          matching: find.byType(GainerReadout),
        ),
      );
      expect(readout.size, GainerReadoutSize.s);
      final text = tester.widget<Text>(find.text(words));
      expect(text.style?.fontFamily, GainerFonts.sans);
      expect(text.style?.color, colors.secondaryText);
    }

    final lead2 = tester.widget<GainerScale>(
      find.byKey(const ValueKey('ring')),
    );
    expect(lead2.emphasis, GainerScaleEmphasis.lead);
    expect(lead2.progress, 0.527);
    expect(lead2.endLabel, '2.400 Ziel');
    expect(lead2.semanticsLabel, '1.264 von 2.400 Kilokalorien');

    // Makros: Name, Wert „105 / 165 g“ in Geist 600 mit tnum, Nebenskala.
    final value = tester.widget<Text>(find.text('105 / 165 g'));
    expect(value.style?.fontFamily, GainerFonts.sans);
    expect(value.style?.fontWeight, FontWeight.w600);
    expect(
      value.style?.fontFeatures,
      contains(const FontFeature.tabularFigures()),
    );
    expect(_scales(tester, GainerScaleEmphasis.secondary), hasLength(3));
    expect(find.text('noch 60 g'), findsOneWidget);
    // Über Ziel: Warnsymbol und Warnfarbe, Skala über 1.
    final over = tester.widget<GainerWarningText>(
      find.widgetWithText(GainerWarningText, '12 g über Ziel'),
    );
    expect(over.message, '12 g über Ziel');
    expect(
      _scales(tester, GainerScaleEmphasis.secondary).last.progress,
      greaterThan(1),
    );
    // Keine Farbpunkte, kein Ring.
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Container &&
            widget.decoration is BoxDecoration &&
            (widget.decoration! as BoxDecoration).shape == BoxShape.circle,
      ),
      findsNothing,
    );
    expect(find.text('Ballaststoffe nicht erfasst'), findsOneWidget);
    // Genau eine Signalfläche: die Füllung der Leitskala.
    expect(find.byType(GainerSignalSurface), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('über Ziel: „312 kcal über Ziel“ in Warnfarbe mit Symbol', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, _summary(exceeded: true));
    final lead = tester.widget<GainerReadout>(
      find.byKey(const ValueKey('centre')),
    );
    expect(lead.value, '312');
    expect(lead.color, colors.warning);
    expect(find.widgetWithText(GainerWarningText, 'über Ziel'), findsOneWidget);
    expect(find.text('übrig'), findsNothing);
    expect(find.bySemanticsLabel('312 Kilokalorien über Ziel'), findsOneWidget);
    expect(
      tester.widget<GainerScale>(find.byKey(const ValueKey('ring'))).progress,
      greaterThan(1),
    );
    // Über Ziel ist keine Signalfläche mehr.
    expect(find.byType(GainerSignalSurface), findsNothing);
    semantics.dispose();
  });

  testWidgets('ohne Ziel: nur die gegessene Menge, keine Skala', (
    tester,
  ) async {
    await _pump(tester, _summary(withTarget: false));
    final lead = tester.widget<GainerReadout>(
      find.byKey(const ValueKey('centre')),
    );
    expect(lead.value, '1.264');
    expect(lead.unit, 'kcal');
    expect(find.text('gegessen'), findsOneWidget);
    expect(find.byKey(const ValueKey('ring')), findsNothing);
    expect(_scales(tester, GainerScaleEmphasis.lead), isEmpty);
  });

  testWidgets('GainerMacroValue braucht keine Farbe mehr', (tester) async {
    // Kompiliert ohne `color`; eine übergebene Farbe wird ignoriert.
    const macro = GainerMacroValue(
      name: 'Protein',
      value: '82 g',
      color: Color(0xFF0000FF),
    );
    await _pump(
      tester,
      const GainerNutritionSummary(eaten: '1.000', macros: [macro]),
    );
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is ColoredBox && widget.color == const Color(0xFF0000FF),
      ),
      findsNothing,
    );
  });

  // Ab 1,15 immer Zeilen; darunter Spalten, solange Name, Wert und jedes
  // Wort des Rests in eine Spalte passen. „105 / 165 g“ ist bei 1,1 mit
  // Geist 104 pt breit, auf 393 pt bleiben je Spalte 102 pt.
  group('Makrospalten werden ab 1,15 oder bei Platzmangel zu Zeilen', () {
    setUpAll(loadGainerFonts);

    for (final (width, scale, rows) in [
      (393.0, 1.0, false),
      (393.0, 1.1, true),
      (430.0, 1.1, false),
      (430.0, 1.15, true),
      (393.0, 1.15, true),
      (393.0, 2.0, true),
      (320.0, 1.1, true),
      (320.0, 1.15, true),
      (320.0, 2.0, true),
    ]) {
      testWidgets('$width pt, Textgröße $scale', (tester) async {
        await _pump(tester, _summary(), width: width, textScale: scale);
        _expectNothingCut(tester);
        final protein = tester.getRect(find.text('Protein'));
        final carbs = tester.getRect(find.text('Kohlenhydrate'));
        if (rows) {
          expect(carbs.top, greaterThanOrEqualTo(protein.bottom));
        } else {
          expect(carbs.top, moreOrLessEquals(protein.top));
        }
        // Alles bleibt in der Breite des Panels.
        for (final text in [
          '1.136',
          'kcal',
          '2.400',
          '105 / 165 g',
          '12 g über Ziel',
        ]) {
          final rect = tester.getRect(find.text(text).first);
          expect(rect.left, greaterThanOrEqualTo(32 - 0.5), reason: text);
          expect(rect.right, lessThanOrEqualTo(width - 32 + 0.5), reason: text);
        }
      });
    }
  });

  testWidgets('veralteter Kalorienring zeichnet eine Leitskala', (
    tester,
  ) async {
    await _pump(
      tester,
      const GainerCalorieRing(
        progress: 0.4,
        exceeded: false,
        value: '1.200',
        label: 'kcal übrig',
        centreKey: ValueKey('centre'),
      ),
    );
    expect(
      tester.widget<GainerReadout>(find.byKey(const ValueKey('centre'))).value,
      '1.200',
    );
    expect(_scales(tester, GainerScaleEmphasis.lead), hasLength(1));
    expect(find.text('kcal übrig'), findsOneWidget);
  });

  testWidgets('Fortschrittsbalken ist eine Nebenskala, Farbe und Höhe '
      'werden ignoriert', (tester) async {
    await _pump(
      tester,
      const GainerProgressBar(
        consumed: 1.2,
        target: 2,
        height: 10,
        color: Color(0xFF00FF00),
      ),
    );
    final scale = tester.widget<GainerScale>(find.byType(GainerScale));
    expect(scale.emphasis, GainerScaleEmphasis.secondary);
    expect(scale.progress, moreOrLessEquals(0.6));
    await _pump(tester, const GainerProgressBar(consumed: 3, target: 2));
    expect(
      tester.widget<GainerScale>(find.byType(GainerScale)).progress,
      greaterThan(1),
    );
    await _pump(
      tester,
      const GainerProgressBar(consumed: 3, target: 2, warnWhenExceeded: false),
    );
    expect(tester.widget<GainerScale>(find.byType(GainerScale)).progress, 1);
  });
}
