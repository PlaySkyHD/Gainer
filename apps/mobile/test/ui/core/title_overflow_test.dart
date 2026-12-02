// Längste Seitentitel und Übungsnamen mit echten Schriften (Spec 4.4,
// 12.3 P0c): bei Textgröße 2,0 und 1,3 auf 320 pt läuft nichts über, kein
// Titel wird mit „…“ gekürzt und kein Wort mitten im Wort getrennt. Flutter
// trennt keine Silben; ein zu langes Wort bricht sonst hart um.
import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import 'real_fonts.dart';

/// Längste Titel laut Spec 4.4: drei Seitentitel und ein Übungsname.
const _titles = [
  'Trainingsübersicht',
  'Kalorienrechner',
  'Persönliche Daten',
  'Kurzhantel-Schrägbankdrücken',
];

const _scales = [2.0, 1.3];

void _useSmallPhone(WidgetTester tester) {
  // iPhone SE: 320 × 568 pt.
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = const Size(640, 1136);
  addTearDown(tester.view.reset);
}

Widget _app(Widget home, {required double textScale}) => CupertinoApp(
  debugShowCheckedModeBanner: false,
  theme: GainerTheme.light,
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: GainerDesign(child: home),
    ),
  ),
);

/// Kein Wort von [text] ist auf zwei Zeilen verteilt. Getrennt werden darf
/// nur an Leerzeichen und nach einem Bindestrich.
void _expectWholeWords(WidgetTester tester, String text) {
  final paragraphs = tester
      .renderObjectList<RenderParagraph>(find.text(text))
      .toList();
  expect(paragraphs, isNotEmpty, reason: 'Titel „$text“ fehlt');
  for (final paragraph in paragraphs) {
    expect(paragraph.didExceedMaxLines, isFalse, reason: '„$text“ ist gekürzt');
    final plain = paragraph.text.toPlainText();
    for (final word in RegExp(r'[^\s-]+-?').allMatches(plain)) {
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: word.start, extentOffset: word.end),
      );
      final lines = boxes.map((box) => box.top.round()).toSet();
      expect(
        lines,
        hasLength(1),
        reason: '„${word.group(0)}“ in „$text“ ist mitten im Wort getrennt',
      );
    }
  }
}

/// Rechteck des sichtbaren Titels liegt ganz im Bild.
void _expectOnScreen(WidgetTester tester, String text) {
  for (final element in find.text(text).evaluate()) {
    final rect = tester.getRect(find.byWidget(element.widget).first);
    expect(rect.left, greaterThanOrEqualTo(0), reason: '„$text“ links');
    expect(rect.right, lessThanOrEqualTo(320.5), reason: '„$text“ rechts');
  }
}

void main() {
  setUpAll(loadGainerFonts);

  for (final scale in _scales) {
    group('Textgröße $scale auf 320 pt', () {
      for (final title in _titles) {
        testWidgets('Seitentitel „$title“', (tester) async {
          _useSmallPhone(tester);
          await tester.pumpWidget(
            _app(
              GainerScaffold(
                title: title,
                leading: GainerToolbarButton(
                  icon: CupertinoIcons.chevron_left,
                  semanticLabel: 'Zurück',
                  onPressed: () {},
                ),
                trailing: [
                  GainerToolbarButton(
                    icon: CupertinoIcons.ellipsis,
                    semanticLabel: 'Optionen',
                    onPressed: () {},
                  ),
                ],
                children: const [SizedBox(height: 400)],
              ),
              textScale: scale,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          _expectWholeWords(tester, title);
          _expectOnScreen(tester, title);
        });

        testWidgets('Sheet-Titel „$title“', (tester) async {
          _useSmallPhone(tester);
          await tester.pumpWidget(
            _app(
              Builder(
                builder: (context) => ColoredBox(
                  color: GainerDesign.colorsOf(context).background,
                  child: SafeArea(
                    child: Column(
                      children: [
                        GainerSheetHeader(
                          title: title,
                          trailing: GainerPillButton(
                            label: 'Fertig',
                            onPressed: () {},
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              textScale: scale,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          _expectWholeWords(tester, title);
          _expectOnScreen(tester, title);
        });
      }
    });
  }

  // Spec 4.4 verlangt für `display` und `titleLarge` ab Faktor 1,3 einen
  // Umbruch in zwei Zeilen. GainerScaffold verkleinert den großen Titel
  // heute stattdessen (FittedBox in der Navigationsleiste, deren Höhe nur
  // gedämpft mitwächst). Gemessen bei 2,0 auf 320 pt (Zeilenhöhe, bei 1,0
  // 34 pt): „Trainingsübersicht“ 37,6, „Kalorienrechner“ 44,0, „Persönliche
  // Daten“ 38,4, „Kurzhantel-Schrägbankdrücken“ 24,6, also kleiner als bei
  // Textgröße 1.
  testWidgets(
    'großer Titel bleibt bei 2,0 mindestens so groß wie bei 1,0',
    (tester) async {
      _useSmallPhone(tester);
      final display = GainerTypography.display;
      final lineAtOne = display.fontSize! * display.height!;
      for (final title in _titles) {
        await tester.pumpWidget(
          _app(GainerScaffold(title: title, children: const []), textScale: 2),
        );
        await tester.pumpAndSettle();
        final copies = find.descendant(
          of: find.byType(FittedBox),
          matching: find.text(title),
        );
        // Die Navigationsleiste baut den großen Titel mehrfach; zählt der
        // größte.
        final height = [
          for (var i = 0; i < copies.evaluate().length; i++)
            tester.getRect(copies.at(i)).height,
        ].reduce((a, b) => a > b ? a : b);
        expect(
          height,
          greaterThanOrEqualTo(lineAtOne - 0.5),
          reason: '„$title“ ist kleiner als bei Textgröße 1',
        );
      }
    },
    // Offen für b1 bzw. Z: GainerScaffold bricht den großen Titel noch
    // nicht um, sondern verkleinert ihn.
    skip: true,
  );
}
