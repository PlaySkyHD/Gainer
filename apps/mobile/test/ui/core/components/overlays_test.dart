import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';

import 'component_harness.dart';

const _sheetActions = [
  GainerSheetAction<String>(
    label: 'Verschieben',
    icon: CupertinoIcons.arrow_up_arrow_down,
    value: 'move',
  ),
  GainerSheetAction<String>(
    label: 'Löschen',
    icon: CupertinoIcons.trash,
    value: 'delete',
    destructive: true,
  ),
];

/// Öffnet ein Sheet über einen Button; jedes Ergebnis (auch null) landet in `results`.
Future<void> _openSheet(WidgetTester tester, List<Object?> results) async {
  await tester.pumpWidget(
    componentHarness(
      child: Builder(
        builder: (context) => CupertinoButton(
          onPressed: () => showGainerActionSheet<String>(
            context: context,
            title: 'Bankdrücken',
            quickActions: _sheetActions,
          ).then(results.add),
          child: const Text('Öffnen'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Öffnen'));
  await tester.pumpAndSettle();
  expect(find.text('Bankdrücken'), findsOneWidget);
}

void main() {
  group('GainerActionSheet', () {
    testWidgets('schließt per X ohne Ergebnis', (tester) async {
      final results = <Object?>[];
      await _openSheet(tester, results);

      await tester.tap(find.bySemanticsLabel('Schließen'));
      await tester.pumpAndSettle();

      expect(results, [null]);
      expect(find.text('Bankdrücken'), findsNothing);
    });

    testWidgets('schließt per Wischen nach unten ohne Ergebnis', (
      tester,
    ) async {
      final results = <Object?>[];
      await _openSheet(tester, results);

      await tester.fling(find.text('Bankdrücken'), const Offset(0, 400), 1500);
      await tester.pumpAndSettle();

      expect(results, [null]);
      expect(find.text('Bankdrücken'), findsNothing);
    });

    testWidgets('liefert die gewählte Aktion', (tester) async {
      final results = <Object?>[];
      await _openSheet(tester, results);

      await tester.tap(find.text('Verschieben'));
      await tester.pumpAndSettle();

      expect(results, ['move']);
    });
  });

  group('GainerStackedDialog', () {
    Future<void> openDialog(WidgetTester tester, List<Object?> results) async {
      await tester.pumpWidget(
        componentHarness(
          child: Builder(
            builder: (context) => CupertinoButton(
              onPressed: () => showGainerStackedDialog<String>(
                context: context,
                title: 'Training löschen?',
                message: 'Dieser Vorgang kann nicht rückgängig gemacht werden.',
                actions: const [
                  GainerDialogAction(label: 'Abbrechen', value: 'cancel'),
                  GainerDialogAction(
                    label: 'Löschen',
                    value: 'delete',
                    destructive: true,
                  ),
                ],
              ).then(results.add),
              child: const Text('Öffnen'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Öffnen'));
      await tester.pumpAndSettle();
      expect(find.text('Training löschen?'), findsOneWidget);
    }

    testWidgets('liefert die gewählte Aktion', (tester) async {
      final results = <Object?>[];
      await openDialog(tester, results);

      await tester.tap(find.text('Löschen'));
      await tester.pumpAndSettle();

      expect(results, ['delete']);
    });

    testWidgets('hat keine Standardaktion: Return bestätigt nichts', (
      tester,
    ) async {
      final results = <Object?>[];
      await openDialog(tester, results);

      await pressReturn(tester);
      await tester.pumpAndSettle();

      expect(results, isEmpty);
      expect(find.text('Training löschen?'), findsOneWidget);
    });
  });

  group('GainerStackedDialog bei großer Schrift', () {
    testWidgets('bei 200 % bricht kein Knopf mitten im Wort um', (
      tester,
    ) async {
      await tester.pumpWidget(_dialog(textScale: 2));
      expect(_lines(tester, 'Weitertrainieren'), 1);
      expect(tester.takeException(), isNull);
    });
  });
}

Widget _dialog({double textScale = 1}) => CupertinoApp(
  home: MediaQuery(
    data: MediaQueryData(
      size: const Size(393, 852),
      textScaler: TextScaler.linear(textScale),
    ),
    child: const GainerStackedDialog<String>(
      title: '8 Sätze ohne Werte',
      message: 'Kniebeuge: Satz 2, 3',
      actions: [
        GainerDialogAction(
          label: 'Vorwerte übernehmen',
          value: 'fill',
          isDefault: true,
        ),
        GainerDialogAction(
          label: 'Ohne Werte beenden',
          value: 'finish',
          destructive: true,
        ),
        GainerDialogAction(
          label: 'Weitertrainieren',
          value: 'back',
          isCancel: true,
        ),
      ],
    ),
  ),
);

/// Zeilen, auf die ein Text umbricht.
int _lines(WidgetTester tester, String text) {
  final paragraph = tester.renderObject<RenderParagraph>(find.text(text));
  final boxes = paragraph.getBoxesForSelection(
    TextSelection(baseOffset: 0, extentOffset: text.length),
  );
  return boxes.map((box) => box.top.round()).toSet().length;
}
