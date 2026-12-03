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

    testWidgets('findet auch Sans-Abschnittstitel (R5 D.3)', (tester) async {
      await tester.pumpWidget(
        componentHarness(
          child: const Column(
            children: [
              GainerSectionHeader(title: 'Training & Gesundheit'),
              GainerSectionHeader(title: 'Gewicht'),
              GainerGroupedSection(
                header: 'Pläne',
                children: [SizedBox(height: 44)],
              ),
            ],
          ),
        ),
      );
      expect(findKennung('Training & Gesundheit'), findsOneWidget);
      expect(findKennung('Gewicht'), findsOneWidget);
      expect(findKennung('Pläne'), findsOneWidget);
    });
  });

  group('Abschnittstitel in Geist (R5 D.3)', () {
    testWidgets('Titel in headline, Textfarbe, normale Schreibung, '
        'Überschrift', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        componentHarness(
          child: const GainerSectionHeader(
            title: 'Frühstück',
            trailing: '380 kcal',
          ),
        ),
      );
      final title = tester.widget<Text>(find.text('Frühstück'));
      expect(find.text('FRÜHSTÜCK'), findsNothing);
      expect(title.style?.fontFamily, GainerFonts.sans);
      expect(title.style?.fontSize, GainerTypography.headline.fontSize);
      expect(title.style?.fontWeight, FontWeight.w600);
      expect(title.style?.color, GainerColors.light.primaryText);
      expect(
        tester.getSemantics(find.text('Frühstück')),
        matchesSemantics(label: 'Frühstück', isHeader: true),
      );
      final value = tester.widget<Text>(find.text('380 kcal'));
      expect(value.style?.fontSize, GainerTypography.meta.fontSize);
      expect(value.style?.fontWeight, FontWeight.w400);
      expect(value.style?.color, GainerColors.light.secondaryText);
      expect(
        value.style?.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
      semantics.dispose();
    });

    testWidgets('Titel ist ein eigener Knoten: Wert, Aktion und Zeilen ohne '
        'Tippaktion verschmelzen nicht in die Überschrift', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        componentHarness(
          child: Semantics(
            container: true,
            child: Column(
              children: [
                GainerSectionHeader(
                  title: 'Frühstück',
                  trailing: '380 kcal',
                  action: GainerToolbarButton(
                    key: const ValueKey('add'),
                    icon: CupertinoIcons.add,
                    semanticLabel: 'Zu Frühstück hinzufügen',
                    onPressed: () {},
                  ),
                ),
                const GainerGroupedSection(
                  header: 'Zuletzt verwendet',
                  children: [Text('Haferflocken')],
                ),
              ],
            ),
          ),
        ),
      );
      for (final title in ['Frühstück', 'Zuletzt verwendet']) {
        expect(
          tester.getSemantics(find.text(title)),
          matchesSemantics(label: title, isHeader: true),
          reason: title,
        );
      }
      for (final text in ['380 kcal', 'Haferflocken']) {
        final node = tester.getSemantics(find.text(text));
        expect(node.label, text, reason: text);
        expect(node.flagsCollection.isHeader, isFalse, reason: text);
      }
      expect(
        tester.getSemantics(find.byKey(const ValueKey('add'))),
        isSemantics(
          label: 'Zu Frühstück hinzufügen',
          isButton: true,
          hasTapAction: true,
        ),
      );
      semantics.dispose();
    });

    testWidgets('Aktion steht ganz rechts', (tester) async {
      await tester.pumpWidget(
        componentHarness(
          child: GainerSectionHeader(
            title: 'Frühstück',
            trailing: '380 kcal',
            action: GainerToolbarButton(
              key: const ValueKey('add'),
              icon: CupertinoIcons.add,
              semanticLabel: 'Zu Frühstück hinzufügen',
              onPressed: () {},
            ),
          ),
        ),
      );
      final value = tester.getRect(find.text('380 kcal'));
      final action = tester.getRect(find.byKey(const ValueKey('add')));
      expect(action.left, greaterThanOrEqualTo(value.right));
      expect(action.height, greaterThanOrEqualTo(GainerSizes.minHit));
    });

    testWidgets('Gruppenkopf ist derselbe Sans-Titel', (tester) async {
      await tester.pumpWidget(
        componentHarness(
          child: const GainerGroupedSection(
            header: 'Zuletzt verwendet',
            children: [SizedBox(height: 44)],
          ),
        ),
      );
      final title = tester.widget<Text>(find.text('Zuletzt verwendet'));
      expect(title.style?.fontFamily, GainerFonts.sans);
      expect(title.style?.fontSize, GainerTypography.headline.fontSize);
    });

    testWidgets('Panelkopf bleibt Kennung, zu lang fällt auf footnote', (
      tester,
    ) async {
      await tester.pumpWidget(
        componentHarness(
          child: const Column(
            children: [
              GainerPanelHeader(kennung: 'Gewicht'),
              GainerPanelHeader(kennung: 'Vorschlag prüfen · Open Food Facts'),
            ],
          ),
        ),
      );
      expect(find.text('GEWICHT'), findsOneWidget);
      final fallback = tester.widget<Text>(
        find.text('Vorschlag prüfen · Open Food Facts'),
      );
      expect(fallback.style?.fontSize, GainerTypography.footnote.fontSize);
      expect(fallback.style?.color, GainerColors.light.secondaryText);
    });

    testWidgets('Kicker färbt in colors.kicker', (tester) async {
      await tester.pumpWidget(
        componentHarness(
          world: GainerColorWorlds.mitternacht,
          brightness: Brightness.dark,
          child: const Column(
            children: [
              GainerKennung('Heute · Training', kicker: true),
              GainerKennung('Gewicht'),
            ],
          ),
        ),
      );
      final colors = GainerColorWorlds.mitternacht
          .palettes(Brightness.dark)
          .page;
      expect(
        tester.widget<Text>(find.text('HEUTE · TRAINING')).style?.color,
        colors.kicker,
      );
      expect(
        tester.widget<Text>(find.text('GEWICHT')).style?.color,
        colors.secondaryText,
      );
    });

    testWidgets('Eyebrow des Scaffolds ist ein Kicker', (tester) async {
      await tester.pumpWidget(
        componentHarness(
          world: GainerColorWorlds.mitternacht,
          brightness: Brightness.dark,
          child: const GainerScaffold(
            title: 'Übersicht',
            eyebrow: 'Di · 3. Dezember',
            children: [],
          ),
        ),
      );
      final kennung = tester.widget<GainerKennung>(find.byType(GainerKennung));
      expect(kennung.kicker, isTrue);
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
