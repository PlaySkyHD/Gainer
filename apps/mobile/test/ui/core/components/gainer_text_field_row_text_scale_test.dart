import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import 'component_harness.dart';
import 'display_harness.dart';

/// Die Zeile stapelt die Beschriftung ab `> 1.5`: 1,3 liegt darunter, 1,5 genau
/// an der Schwelle (noch nebeneinander), 1,6 darüber.
const _scales = [1.3, 1.5, 1.6, 2.0];

/// Rahmen des Felds: Fokus 2 pt in Textfarbe, mit „Kontrast erhöhen“ 1 px
/// Feldkontur, sonst keiner.
Border? _frame(WidgetTester tester, String key) {
  final boxes = tester.widgetList<DecoratedBox>(
    find.ancestor(
      of: find.byKey(ValueKey(key)),
      matching: find.byType(DecoratedBox),
    ),
  );
  for (final box in boxes) {
    if (box.position != DecorationPosition.foreground) continue;
    final decoration = box.decoration;
    if (decoration is BoxDecoration && decoration.border is Border?) {
      return decoration.border as Border?;
    }
  }
  return null;
}

void main() {
  for (final scale in _scales) {
    testWidgets('GainerTextFieldRow at 320 pt and text scale $scale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        componentHarness(
          textScale: scale,
          child: const SingleChildScrollView(
            child: Column(
              children: [
                GainerTextFieldRow(
                  label: 'Gewicht pro Stück',
                  unit: 'kg',
                  placeholder: '0',
                  fieldKey: ValueKey('row-unit'),
                ),
                GainerTextFieldRow(
                  label: 'Name',
                  placeholder: 'Lebensmittel',
                  errorText: 'Bitte einen Namen eingeben.',
                  fieldKey: ValueKey('row-error'),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      for (final key in ['row-unit', 'row-error']) {
        final finder = find.byKey(ValueKey(key));
        await tester.scrollUntilVisible(
          finder,
          100,
          scrollable: find
              .byWidgetPredicate(
                (widget) =>
                    widget is Scrollable &&
                    widget.axisDirection == AxisDirection.down,
              )
              .first,
        );
        expect(finder, findsOneWidget);
      }
      expect(find.text('kg'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  group('Feld (Graphit)', () {
    Future<void> pump(
      WidgetTester tester, {
      bool highContrast = false,
      double textScale = 1,
    }) async {
      await tester.pumpWidget(
        displayHarness(
          highContrast: highContrast,
          textScale: textScale,
          child: const Column(
            children: [
              GainerTextFieldRow(
                label: 'Gewicht',
                unit: 'kg',
                placeholder: '82,5',
                fieldKey: ValueKey('field'),
                errorText: 'Bitte eine Zahl eingeben.',
              ),
            ],
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('Fläche `elevatedSurface` mit Radius 8, Fokus als 2-pt-Rand', (
      tester,
    ) async {
      await pump(tester);
      final colors = GainerColors.light;
      final field = tester.widget<CupertinoTextField>(
        find.byKey(const ValueKey('field')),
      );
      final decoration = field.decoration!;
      expect(decoration.color, colors.elevatedSurface);
      expect(decoration.borderRadius, BorderRadius.circular(GainerRadii.field));
      expect(_frame(tester, 'field'), isNull);
      expect(field.placeholderStyle?.color, colors.placeholderText);

      await tester.tap(find.byKey(const ValueKey('field')));
      await tester.pump();
      expect(
        _frame(tester, 'field'),
        Border.all(color: colors.primaryText, width: 2),
      );
    });

    testWidgets('mit „Kontrast erhöhen“ 1 px Feldkontur in Ruhe', (
      tester,
    ) async {
      await pump(tester, highContrast: true);
      expect(
        _frame(tester, 'field'),
        Border.all(color: GainerColors.lightHighContrast.fieldBorder),
      );
    });

    testWidgets('Fehler in Rot mit Achteck', (tester) async {
      await pump(tester);
      final error = find.ancestor(
        of: find.text('Bitte eine Zahl eingeben.'),
        matching: find.byType(Row),
      );
      final glyph = tester.widget<GainerGlyphIcon>(
        find.descendant(
          of: error.first,
          matching: find.byType(GainerGlyphIcon),
        ),
      );
      expect(glyph.glyph, GainerGlyph.error);
      expect(glyph.color, GainerColors.light.destructive);
    });

    testWidgets('gestapelt: Beschriftung in `meta` über dem Feld', (
      tester,
    ) async {
      await pump(tester, textScale: 1.6);
      final label = tester.widget<Text>(find.text('Gewicht'));
      expect(label.style?.fontSize, GainerTypography.meta.fontSize);
      expect(label.style?.color, GainerColors.light.secondaryText);
      expect(
        tester.getRect(find.text('Gewicht')).bottom,
        lessThanOrEqualTo(
          tester.getRect(find.byKey(const ValueKey('field'))).top,
        ),
      );
    });
  });
}
