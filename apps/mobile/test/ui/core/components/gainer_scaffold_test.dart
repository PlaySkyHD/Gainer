// GainerScaffold (Spec 4.4, 6.2): Kennung über dem großen Titel mit Abstand
// zur Kopfzeile, Titel beim Einklappen nie angeschnitten unter den
// Kopftasten, immer genau ein sichtbarer Titel und eine Überschrift für
// VoiceOver.
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import '../real_fonts.dart';

const _trailingKey = ValueKey('scaffold-test-trailing');

Widget _app(Widget home, {double textScale = 1}) => CupertinoApp(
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

/// Seite wie „Training“: gefüllte Kopftasten rechts, langer Inhalt.
Widget _page({
  required String title,
  String? eyebrow,
  bool collapsedTitle = true,
}) => GainerScaffold(
  title: title,
  eyebrow: eyebrow,
  collapsedTitle: collapsedTitle,
  leading: GainerToolbarButton(
    icon: CupertinoIcons.chevron_left,
    semanticLabel: 'Zurück',
    onPressed: () {},
  ),
  trailing: [
    GainerHeaderActionScope(
      child: GainerPillButton(
        key: _trailingKey,
        label: 'Bearbeiten',
        variant: GainerPillVariant.tonal,
        onPressed: () {},
      ),
    ),
    GainerToolbarButton(
      icon: CupertinoIcons.add,
      semanticLabel: 'Hinzufügen',
      onPressed: () {},
    ),
  ],
  children: [
    for (var i = 0; i < 30; i++) SizedBox(height: 60, child: Text('Zeile $i')),
  ],
);

void _useSize(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
}

/// Deckkraft, mit der [element] gemalt wird: Produkt aller `Opacity` und
/// `FadeTransition` darüber.
double _opacityOf(Element element) {
  var opacity = 1.0;
  element.visitAncestorElements((ancestor) {
    final widget = ancestor.widget;
    if (widget is Opacity) opacity *= widget.opacity;
    if (widget is FadeTransition) opacity *= widget.opacity.value;
    return true;
  });
  return opacity;
}

/// Unterkante der Kopfzeile: Kopftasten liegen mittig in der 44-pt-Leiste.
double _barBottom(WidgetTester tester) {
  final key = tester.getRect(find.byType(GainerToolbarButton).first);
  return key.bottom;
}

/// Alle Fassungen des Titels mit Rechteck und Deckkraft. Groß sind die, deren
/// Zeile höher als der kompakte Titel (`headline`, bis 27 pt) ist.
List<({Rect rect, double opacity, bool large})> _titles(
  WidgetTester tester,
  String title,
) => [
  for (final element in find.text(title).evaluate())
    (
      rect: tester.getRect(find.byWidget(element.widget).first),
      opacity: _opacityOf(element),
      large: tester.getRect(find.byWidget(element.widget).first).height > 30,
    ),
];

Future<void> _scrollTo(WidgetTester tester, double offset) async {
  final position = tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position;
  position.jumpTo(offset);
  await tester.pump();
}

void main() {
  setUpAll(loadGainerFonts);

  group('Kennung über dem großen Titel', () {
    testWidgets('steht 8–10 pt unter der Kopfzeile', (tester) async {
      _useSize(tester, const Size(393, 852));
      await tester.pumpWidget(
        _app(
          _page(
            title: 'Übersicht',
            eyebrow: 'Di · 1. Dezember',
            collapsedTitle: false,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final eyebrow = tester.getRect(find.text('DI · 1. DEZEMBER'));
      final gap = eyebrow.top - _barBottom(tester);
      expect(gap, inInclusiveRange(8, 10.5));
      final title = tester.getRect(find.text('Übersicht').first);
      expect(eyebrow.bottom, lessThanOrEqualTo(title.top + 0.5));
      expect(eyebrow.left, moreOrLessEquals(title.left, epsilon: 0.5));
    });

    for (final scale in [1.3, 2.0]) {
      testWidgets('bei Textgröße $scale auf 320 pt mit Abstand und ganz', (
        tester,
      ) async {
        _useSize(tester, const Size(320, 568));
        await tester.pumpWidget(
          _app(
            _page(
              title: 'Trainingsübersicht',
              eyebrow: 'Di · 1. Dezember',
              collapsedTitle: false,
            ),
            textScale: scale,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final eyebrow = tester.getRect(find.text('DI · 1. DEZEMBER'));
        expect(eyebrow.top - _barBottom(tester), greaterThanOrEqualTo(8));
        final title = tester.getRect(find.text('Trainingsübersicht').first);
        expect(eyebrow.bottom, lessThanOrEqualTo(title.top + 0.5));
        expect(title.right, lessThanOrEqualTo(320));
      });
    }
  });

  group('Einklappen', () {
    for (final (name, title, eyebrow, scale, width) in [
      ('kurzer Titel', 'Training', null, 1.0, 393.0),
      ('kurzer Titel bei 2,0', 'Training', null, 2.0, 320.0),
      ('umbrechender Titel', 'Persönliche Daten', null, 2.0, 320.0),
      ('mit Kennung', 'Übersicht', 'Di · 1. Dezember', 1.0, 393.0),
    ]) {
      testWidgets('$name: nie angeschnitten unter den Kopftasten, immer ein '
          'Titel sichtbar', (tester) async {
        _useSize(tester, Size(width, 700));
        await tester.pumpWidget(
          _app(
            _page(title: title, eyebrow: eyebrow),
            textScale: scale,
          ),
        );
        await tester.pumpAndSettle();
        final bar = _barBottom(tester);
        for (var offset = 0.0; offset <= 140; offset += 2) {
          await _scrollTo(tester, offset);
          await tester.pump(const Duration(milliseconds: 300));
          final copies = _titles(tester, title);
          for (final copy in copies.where((c) => c.large)) {
            // Ein großer Titel, dessen Oberkante unter der Kopfzeile
            // verschwindet, ist höchstens noch als Schatten zu sehen.
            // Über den Buchstaben liegt etwa 6 pt Zeilenabstand; erst
            // darunter wird ein Titel sichtbar angeschnitten.
            if (copy.rect.top < bar - 6) {
              expect(
                copy.opacity,
                lessThanOrEqualTo(0.35),
                reason:
                    'Offset $offset: großer Titel angeschnitten bei '
                    'Deckkraft ${copy.opacity}',
              );
            }
          }
          final visible = copies
              .map((c) => c.opacity)
              .fold<double>(0, (a, b) => a > b ? a : b);
          expect(
            visible,
            greaterThanOrEqualTo(0.5),
            reason: 'Offset $offset: kein Titel sichtbar',
          );
        }
      });
    }
  });

  testWidgets('in Ruhe liest VoiceOver genau eine Überschrift', (tester) async {
    final semantics = tester.ensureSemantics();
    _useSize(tester, const Size(393, 852));
    await tester.pumpWidget(_app(_page(title: 'Training')));
    await tester.pumpAndSettle();
    expect(
      find.semantics.byPredicate(
        (node) =>
            node.getSemanticsData().flagsCollection.isHeader &&
            node.label == 'Training',
      ),
      findsOne,
    );
    semantics.dispose();
  });

  for (final (name, eyebrow, title) in [
    ('Titel in der Leiste', null, 'Training'),
    ('Titel mit Kennung in der Liste', 'Di · 1. Dezember', 'Übersicht'),
    ('umbrechender Titel', null, 'Kurzhantel-Schrägbankdrücken'),
  ]) {
    testWidgets('$name: Herunterziehen aktualisiert', (tester) async {
      _useSize(tester, const Size(320, 700));
      var refreshed = 0;
      await tester.pumpWidget(
        _app(
          GainerScaffold(
            title: title,
            eyebrow: eyebrow,
            onRefresh: () async => refreshed++,
            children: const [SizedBox(height: 2000, child: Text('Inhalt'))],
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.timedDrag(
        find.byType(CustomScrollView),
        const Offset(0, 300),
        const Duration(milliseconds: 500),
      );
      await tester.pumpAndSettle();
      expect(refreshed, 1);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('$name: im Querformat steht ein Titel sichtbar da', (
      tester,
    ) async {
      _useSize(tester, const Size(844, 390));
      await tester.pumpWidget(_app(_page(title: title, eyebrow: eyebrow)));
      await tester.pumpAndSettle();
      final visible = _titles(
        tester,
        title,
      ).map((copy) => copy.opacity).fold<double>(0, (a, b) => a > b ? a : b);
      expect(visible, greaterThanOrEqualTo(0.5));
    });
  }
}
