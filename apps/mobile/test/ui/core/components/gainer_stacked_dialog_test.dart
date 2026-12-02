import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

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

void main() {
  testWidgets(
    'Rollen: Standard gefüllt, destruktiv rot, Abbrechen ohne Fläche',
    (tester) async {
      await tester.pumpWidget(_dialog());
      final colors = GainerDesign.colorsOf(
        tester.element(find.text('Vorwerte übernehmen')),
      );
      CupertinoButton button(String label) => tester.widget<CupertinoButton>(
        find.ancestor(
          of: find.text(label),
          matching: find.byType(CupertinoButton),
        ),
      );
      expect(button('Vorwerte übernehmen').color, colors.accentFill);
      expect(
        tester.widget<Text>(find.text('Ohne Werte beenden')).style?.color,
        colors.destructive,
      );
      expect(button('Weitertrainieren').color, CupertinoColors.transparent);
    },
  );

  testWidgets('bei 200 % bricht kein Knopf mitten im Wort um', (tester) async {
    await tester.pumpWidget(_dialog(textScale: 2));
    expect(_lines(tester, 'Weitertrainieren'), 1);
    expect(tester.takeException(), isNull);
  });
}
