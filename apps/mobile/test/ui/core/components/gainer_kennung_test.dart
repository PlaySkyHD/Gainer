import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';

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

    testWidgets(
      'Panelkopf bleibt Kennung, zu lang fällt auf normale Schreibung',
      (tester) async {
        await tester.pumpWidget(
          componentHarness(
            child: const Column(
              children: [
                GainerPanelHeader(kennung: 'Gewicht'),
                GainerPanelHeader(
                  kennung: 'Vorschlag prüfen · Open Food Facts',
                ),
              ],
            ),
          ),
        );
        expect(find.text('GEWICHT'), findsOneWidget);
        expect(find.text('Vorschlag prüfen · Open Food Facts'), findsOneWidget);
      },
    );
  });

  // Mit der breiten Testschrift: Sie misst strenger als Geist.
  group('Abschnittskopf mit Wert', () {
    for (final scale in [2.0]) {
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
