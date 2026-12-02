import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import '../kennung_finder.dart';
import 'component_harness.dart';

void main() {
  group('kennungFits', () {
    test('höchstens zwei Wörter aus Buchstaben und 20 Zeichen', () {
      for (final text in [
        'Ernährung',
        'Als nächstes',
        'Heute · Training',
        'Satz 3 von 3',
        'Pause · von 3:00',
        'Di · 1. Dezember',
        'Cardio & Gesundheit',
        'Cardio & Health',
        'Größe',
      ]) {
        expect(kennungFits(text), isTrue, reason: text);
      }
    });

    test('zu lang, zu viele Wörter, Umbruch oder leer fällt durch', () {
      for (final text in [
        'Training & Gesundheit',
        'Gespeicherte Gerichte',
        'Ruhepuls und HRV',
        'Vorschlag prüfen · Open Food Facts',
        'Zwei\nZeilen',
        '',
        '   ',
      ]) {
        expect(kennungFits(text), isFalse, reason: text);
      }
    });
  });

  test('Versalien ersetzen ß vor dem Großschreiben durch SS', () {
    expect(kennungCase('Größe'), 'GRÖSSE');
    expect(kennungCase('Maße'), 'MASSE');
    expect(kennungCase('Heute · Training'), 'HEUTE · TRAINING');
  });

  testWidgets('zeigt Versalien in Geist Mono und Sekundärtext', (tester) async {
    await tester.pumpWidget(
      componentHarness(child: const GainerKennung('Größe')),
    );
    final text = tester.widget<Text>(find.text('GRÖSSE'));
    expect(text.style?.fontFamily, GainerFonts.mono);
    expect(text.style?.fontSize, GainerTypography.kennung.fontSize);
    expect(text.style?.color, GainerColors.light.secondaryText);
    expect(text.maxLines, isNull, reason: 'Kennungen kürzen nie mit „…“');
  });

  testWidgets('VoiceOver liest normale Schreibung statt Versalien', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      componentHarness(
        child: const Column(
          children: [
            GainerKennung('Größe'),
            GainerKennung('Heute · Training'),
            GainerKennung(
              'Satz 3 von 3',
              semanticsLabel: 'Satz 3 von 3 Sätzen',
            ),
          ],
        ),
      ),
    );
    expect(find.bySemanticsLabel('Größe'), findsOneWidget);
    expect(find.bySemanticsLabel('GRÖSSE'), findsNothing);
    expect(find.bySemanticsLabel('Heute, Training'), findsOneWidget);
    expect(find.bySemanticsLabel('Satz 3 von 3 Sätzen'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('eine eigene Farbe ersetzt den Sekundärtext', (tester) async {
    await tester.pumpWidget(
      componentHarness(
        child: Builder(
          builder: (context) => GainerKennung(
            'Gewicht',
            color: GainerDesign.colorsOf(context).primaryText,
          ),
        ),
      ),
    );
    expect(
      tester.widget<Text>(find.text('GEWICHT')).style?.color,
      GainerColors.light.primaryText,
    );
  });

  group('findKennung', () {
    testWidgets('findet Kennungen über Text oder Semantik-Label, ohne '
        'eingeschaltete Semantik', (tester) async {
      await tester.pumpWidget(
        componentHarness(
          child: const Column(
            children: [
              GainerKennung('Kennzahlen'),
              GainerKennung('Satz 3 von 3', semanticsLabel: 'Dritter Satz'),
            ],
          ),
        ),
      );
      expect(findKennung('Kennzahlen'), findsOneWidget);
      expect(findKennung('Satz 3 von 3'), findsOneWidget);
      expect(findKennung('Dritter Satz'), findsOneWidget);
      expect(findKennung('Gewicht'), findsNothing);
    });

    testWidgets('findet auch einen Abschnittskopf im Rückfall auf Geist', (
      tester,
    ) async {
      await tester.pumpWidget(
        componentHarness(
          child: const Column(
            children: [
              GainerSectionHeader(title: 'Training & Gesundheit'),
              GainerSectionHeader(title: 'Gewicht'),
            ],
          ),
        ),
      );
      expect(findKennung('Training & Gesundheit'), findsOneWidget);
      expect(findKennung('Gewicht'), findsOneWidget);
    });
  });

  // Mit der breiten Testschrift: Sie misst strenger als Geist.
  group('Abschnittskopf mit Wert', () {
    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('läuft bei Textgröße $scale auf 320 pt nicht über', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 568);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          componentHarness(
            textScale: scale,
            child: const Column(
              children: [
                GainerSectionHeader(
                  title: 'Oktober 2026',
                  trailing: '2 Trainings',
                ),
                GainerSectionHeader(
                  title: 'Gespeicherte Gerichte',
                  trailing: '1.234 kcal',
                ),
              ],
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        // Ein kurzer Wert lässt dem Titel den Rest der Zeile.
        final title = tester.getRect(findKennung('Oktober 2026'));
        final value = tester.getRect(find.text('2 Trainings'));
        expect(value.left, greaterThanOrEqualTo(title.right));
      });
    }
  });
}
