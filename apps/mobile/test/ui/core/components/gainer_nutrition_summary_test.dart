import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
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
  bool compact = false,
}) => GainerNutritionSummary(
  compact: compact,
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
  const colors = GainerColors.light;

  testWidgets('mit Ziel: Kalorienbogen mit „kcal übrig“, Summen rechts, '
      'farbige Makrobalken (R5 D.1, D.2)', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, _summary(secondary: 'Ballaststoffe nicht erfasst'));

    final arc = tester.widget<GainerCalorieArc>(
      find.byKey(const ValueKey('ring')),
    );
    expect(arc.progress, 0.527);
    expect(arc.semanticsLabel, '1.264 von 2.400 Kilokalorien');
    expect(find.bySemanticsLabel('1.264 von 2.400 Kilokalorien'), findsOne);

    final lead = tester.widget<GainerReadout>(
      find.byKey(const ValueKey('centre')),
    );
    expect(lead.value, '1.136');
    expect(lead.unit, isNull);
    expect(lead.size, GainerReadoutSize.l);
    final word = tester.widget<Text>(find.text('kcal übrig'));
    expect(word.style?.fontSize, GainerTypography.footnote.fontSize);
    expect(word.style?.fontWeight, FontWeight.w500);
    expect(word.style?.color, colors.secondaryText);
    expect(find.bySemanticsLabel('1.136 Kilokalorien übrig'), findsOneWidget);

    // Summen: Zahlen und Wörter in Sekundärtext, nur die Mitte dominiert.
    for (final (number, words) in [('1.264', 'gegessen'), ('2.400', 'Ziel')]) {
      final readout = tester.widget<GainerReadout>(
        find.ancestor(
          of: find.text(number),
          matching: find.byType(GainerReadout),
        ),
      );
      expect(readout.size, GainerReadoutSize.s);
      expect(readout.color, colors.secondaryText);
      final text = tester.widget<Text>(find.text(words));
      expect(text.style?.fontFamily, GainerFonts.sans);
      expect(text.style?.color, colors.secondaryText);
    }
    expect(
      find.bySemanticsLabel(
        '1.264 Kilokalorien gegessen, Ziel 2.400 Kilokalorien',
      ),
      findsOneWidget,
    );
    // Keine Leitskala mehr unter 1,3.
    expect(_scales(tester, GainerScaleEmphasis.lead), isEmpty);

    // Makros: drei Balken in fester Reihenfolge mit Domänenfarbe.
    final bars = tester.widgetList<GainerMacroBar>(find.byType(GainerMacroBar));
    expect(bars.map((bar) => bar.macro), GainerMacro.values);
    final value = tester.widget<Text>(find.text('105 / 165 g'));
    expect(value.style?.fontFamily, GainerFonts.sans);
    expect(value.style?.fontWeight, FontWeight.w600);
    expect(
      value.style?.fontFeatures,
      contains(const FontFeature.tabularFigures()),
    );
    final macroScales = _scales(tester, GainerScaleEmphasis.macro).toList();
    expect(macroScales.map((scale) => scale.fill), [
      colors.protein,
      colors.carbohydrate,
      colors.fat,
    ]);
    expect(find.text('noch 60 g'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Protein, 105 / 165 g, noch 60 g'),
      findsOneWidget,
    );
    // Über Ziel: Warnsymbol und Warnfarbe, Skala über 1.
    final over = tester.widget<GainerWarningText>(
      find.widgetWithText(GainerWarningText, '12 g über Ziel'),
    );
    expect(over.message, '12 g über Ziel');
    expect(macroScales.last.progress, greaterThan(1));
    expect(find.text('Ballaststoffe nicht erfasst'), findsOneWidget);
    // Genau eine Signalfläche: die Füllung des Bogens.
    expect(find.byType(GainerSignalSurface), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('über Ziel: „312“ in Warnfarbe mit „über Ziel“ im Bogen', (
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
    expect(find.text('kcal übrig'), findsNothing);
    expect(find.bySemanticsLabel('312 Kilokalorien über Ziel'), findsOneWidget);
    expect(
      tester
          .widget<GainerCalorieArc>(find.byKey(const ValueKey('ring')))
          .progress,
      greaterThan(1),
    );
    // Über Ziel ist keine Signalfläche mehr.
    expect(find.byType(GainerSignalSurface), findsNothing);
    semantics.dispose();
  });

  testWidgets('ohne Ziel: nur die gegessene Menge, kein Bogen, keine Skala', (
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
    expect(find.byType(GainerCalorieArc), findsNothing);
    expect(_scales(tester, GainerScaleEmphasis.lead), isEmpty);
  });

  group('Rückfall auf die Leitskala', () {
    for (final (scale, arc) in [(1.29, true), (1.3, false), (2.0, false)]) {
      testWidgets('Textgröße $scale: ${arc ? 'Bogen' : 'Skala'}', (
        tester,
      ) async {
        await _pump(tester, _summary(), textScale: scale);
        expect(
          find.byType(GainerCalorieArc),
          arc ? findsOneWidget : findsNothing,
        );
        final lead = _scales(tester, GainerScaleEmphasis.lead);
        expect(lead, arc ? isEmpty : hasLength(1));
        if (!arc) {
          final ring = tester.widget<GainerScale>(
            find.byKey(const ValueKey('ring')),
          );
          expect(ring.endLabel, '2.400 Ziel');
          expect(ring.semanticsLabel, '1.264 von 2.400 Kilokalorien');
          expect(
            tester
                .widget<GainerReadout>(find.byKey(const ValueKey('centre')))
                .size,
            GainerReadoutSize.xl,
          );
          expect(find.text('übrig'), findsOneWidget);
        }
      });
    }

    testWidgets('mit 6 Zeichen in der Mitte gilt der Rückfall', (tester) async {
      await _pump(
        tester,
        const GainerNutritionSummary(
          ringKey: ValueKey('ring'),
          centreKey: ValueKey('centre'),
          eaten: '1.000',
          target: '12.000',
          remaining: '11.000',
          progress: 0.08,
          macros: [],
        ),
      );
      expect(find.byType(GainerCalorieArc), findsNothing);
      expect(_scales(tester, GainerScaleEmphasis.lead), hasLength(1));
    });

    test('Schwelle', () {
      expect(GainerNutritionSummary.arcUntil, 1.3);
    });
  });

  group('Anordnung', () {
    setUpAll(loadGainerFonts);

    testWidgets('393 pt: Summen rechts vom Bogen', (tester) async {
      await _pump(tester, _summary(), width: 393);
      final arc = tester.getRect(find.byType(GainerCalorieArc));
      final eaten = tester.getRect(find.text('gegessen'));
      expect(eaten.left, greaterThanOrEqualTo(arc.right + 16 - 0.5));
      // Senkrecht mittig zu M.
      final totals = tester.getRect(
        find.bySemanticsLabel(
          '1.264 Kilokalorien gegessen, Ziel 2.400 Kilokalorien',
        ),
      );
      expect(totals.center.dy, moreOrLessEquals(arc.top + 96, epsilon: 1));
    });

    for (final width in [320.0, 375.0]) {
      testWidgets('$width pt: Summen in einer Zeile unter dem Bogen', (
        tester,
      ) async {
        await _pump(tester, _summary(), width: width);
        final arc = tester.getRect(find.byType(GainerCalorieArc));
        final eaten = tester.getRect(find.text('gegessen'));
        final target = tester.getRect(find.text('Ziel'));
        expect(eaten.top, greaterThanOrEqualTo(arc.bottom));
        expect(target.top, moreOrLessEquals(eaten.top, epsilon: 1));
        expect(find.text('·'), findsOneWidget);
        // Der Bogen steht mittig.
        expect(arc.center.dx, moreOrLessEquals(width / 2, epsilon: 1));
      });
    }

    for (final scale in [1.29, 2.0]) {
      testWidgets('kein Überlauf auf 320 pt bei Textgröße $scale', (
        tester,
      ) async {
        await _pump(tester, _summary(), width: 320, textScale: scale);
        _expectNothingCut(tester);
      });
    }
  });

  testWidgets('Makros ohne Angabe folgen der Position, mit Angabe der '
      'Angabe', (tester) async {
    await _pump(
      tester,
      const GainerNutritionSummary(
        eaten: '1.000',
        macros: [
          GainerMacroValue(name: 'Fett', value: '30 g', macro: GainerMacro.fat),
          GainerMacroValue(name: 'Kohlenhydrate', value: '120 g'),
        ],
      ),
    );
    final bars = tester.widgetList<GainerMacroBar>(find.byType(GainerMacroBar));
    expect(bars.map((bar) => bar.macro), [
      GainerMacro.fat,
      GainerMacro.carbohydrate,
    ]);
  });

  testWidgets('ab dem vierten Makro ohne Angabe schlägt ein assert an', (
    tester,
  ) async {
    await _pump(
      tester,
      const GainerNutritionSummary(
        eaten: '1.000',
        macros: [
          GainerMacroValue(name: 'Protein', value: '1 g'),
          GainerMacroValue(name: 'Kohlenhydrate', value: '1 g'),
          GainerMacroValue(name: 'Fett', value: '1 g'),
          GainerMacroValue(name: 'Ballaststoffe', value: '1 g'),
        ],
      ),
    );
    expect(tester.takeException(), isAssertionError);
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

  // Council R4 (Nit 6): An einem anderen Tag hat nicht jedes Makro ein Ziel.
  // In Spalten steht jeder Wert unter seinem Namen, damit „105 / 165 g“ und
  // „161 g“ auf derselben Höhe liegen.
  group('Makrospalten: Werte mit und ohne Ziel im selben Raster', () {
    setUpAll(loadGainerFonts);

    for (final withTarget in [true, false]) {
      testWidgets('Protein ${withTarget ? 'mit' : 'ohne'} Ziel', (
        tester,
      ) async {
        await _pump(
          tester,
          GainerNutritionSummary(
            eaten: '1.264',
            macros: [
              withTarget
                  ? _macros.first
                  : const GainerMacroValue(name: 'Protein', value: '105 g'),
              const GainerMacroValue(name: 'Kohlenhydrate', value: '161 g'),
              const GainerMacroValue(name: 'Fett', value: '87 g'),
            ],
          ),
          width: 393,
        );
        _expectNothingCut(tester);
        final names = ['Protein', 'Kohlenhydrate', 'Fett'];
        final values = [withTarget ? '105 / 165 g' : '105 g', '161 g', '87 g'];
        final nameTop = tester.getTopLeft(find.text(names.first)).dy;
        final valueTop = tester.getTopLeft(find.text(values.first)).dy;
        for (final (index, name) in names.indexed) {
          final nameRect = tester.getRect(find.text(name));
          final valueRect = tester.getRect(find.text(values[index]));
          final bar = tester.getRect(
            find.ancestor(
              of: find.text(name),
              matching: find.byType(GainerMacroBar),
            ),
          );
          expect(nameRect.top, moreOrLessEquals(nameTop), reason: name);
          expect(valueRect.top, moreOrLessEquals(valueTop), reason: name);
          expect(
            valueRect.top,
            greaterThanOrEqualTo(nameRect.bottom),
            reason: name,
          );
          expect(valueRect.left, moreOrLessEquals(bar.left), reason: name);
        }
      });
    }
  });

  testWidgets('Fortschrittsbalken ist eine Nebenskala', (tester) async {
    await _pump(tester, const GainerProgressBar(consumed: 1.2, target: 2));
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

  group('kompakt für die Übersicht (Council R4 N5)', () {
    setUpAll(loadGainerFonts);

    testWidgets('Textgröße 1,0: kompakter Bogen, engere Abstände', (
      tester,
    ) async {
      await _pump(tester, _summary(), width: 393);
      final regular = tester.getSize(find.byType(GainerNutritionSummary));
      await _pump(tester, _summary(compact: true), width: 393);
      expect(
        tester.widget<GainerCalorieArc>(find.byType(GainerCalorieArc)).geometry,
        GainerCalorieArcGeometry.compact,
      );
      expect(
        tester.getSize(find.byType(GainerCalorieArc)),
        GainerCalorieArcGeometry.compact.size,
      );
      final compact = tester.getSize(find.byType(GainerNutritionSummary));
      // Bogen 28 pt niedriger, Abstände um die Haarlinie je 4 pt enger.
      expect(regular.height - compact.height, greaterThanOrEqualTo(28 + 8));
      // Summen weiter rechts vom Bogen, senkrecht mittig zu M.
      final arc = tester.getRect(find.byType(GainerCalorieArc));
      final eaten = tester.getRect(find.text('gegessen'));
      expect(eaten.left, greaterThanOrEqualTo(arc.right + 16 - 0.5));
      final totals = tester.getRect(
        find.bySemanticsLabel(
          '1.264 Kilokalorien gegessen, Ziel 2.400 Kilokalorien',
        ),
      );
      expect(totals.center.dy, moreOrLessEquals(arc.top + 84, epsilon: 1));
    });

    testWidgets('ohne compact bleibt der große Bogen (Essen-Tab)', (
      tester,
    ) async {
      await _pump(tester, _summary(), width: 393);
      expect(
        tester.getSize(find.byType(GainerCalorieArc)),
        GainerCalorieArc.size,
      );
    });

    for (final (scale, size) in [
      (1.09, GainerCalorieArcGeometry.compact.size),
      (1.1, GainerCalorieArc.size),
      (1.29, GainerCalorieArc.size),
    ]) {
      testWidgets('Textgröße $scale: Bogen $size', (tester) async {
        await _pump(tester, _summary(compact: true), textScale: scale);
        expect(GainerNutritionSummary.compactArcUntil, 1.1);
        expect(tester.getSize(find.byType(GainerCalorieArc)), size);
      });
    }

    for (final width in [320.0, 393.0]) {
      for (final scale in [1.0, 1.09]) {
        for (final (rest, exceeded, word) in [
          ('1.136', false, 'kcal übrig'),
          ('9.999', false, 'kcal übrig'),
          ('120', true, 'über Ziel'),
        ]) {
          testWidgets('Mitte $rest passt in den kompakten Bogen auf $width pt '
              'bei $scale', (tester) async {
            await _pump(
              tester,
              GainerNutritionSummary(
                compact: true,
                eaten: exceeded ? '2.520' : '1.264',
                target: '2.400',
                remaining: rest,
                exceeded: exceeded,
                progress: exceeded ? 1.05 : 0.527,
                centreKey: const ValueKey('centre'),
                macros: const [],
              ),
              width: width,
              textScale: scale,
            );
            expect(tester.takeException(), isNull);
            const geometry = GainerCalorieArcGeometry.compact;
            final m =
                tester.getTopLeft(find.byType(GainerCalorieArc)) +
                geometry.centre;
            final number = tester.getRect(find.byKey(const ValueKey('centre')));
            final below = tester.getRect(
              exceeded
                  ? find.widgetWithText(GainerWarningText, word)
                  : find.text(word),
            );
            for (final rect in [number, below]) {
              for (final corner in [
                rect.topLeft,
                rect.topRight,
                rect.bottomLeft,
                rect.bottomRight,
              ]) {
                // 4 pt Luft zum inneren Bandrand (65 pt).
                expect(
                  (corner - m).distance,
                  lessThanOrEqualTo(geometry.innerRadius - 4),
                  reason: '$corner zu weit von $m',
                );
              }
            }
            expect(number.center.dy, moreOrLessEquals(m.dy - 8, epsilon: 1));
          });
        }
      }
    }

    for (final scale in [1.09, 1.29, 2.0]) {
      testWidgets('kompakt: kein Überlauf auf 320 pt bei Textgröße $scale', (
        tester,
      ) async {
        await _pump(
          tester,
          _summary(compact: true),
          width: 320,
          textScale: scale,
        );
        _expectNothingCut(tester);
      });
    }
  });
}
