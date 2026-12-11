import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';

import 'component_harness.dart';
import 'display_harness.dart';

/// Die Zeile stapelt die Beschriftung ab `> 1.5`: 1,5 liegt genau an der
/// Schwelle (noch nebeneinander), 2,0 weit darüber.
const _scales = [1.5, 2.0];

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

    testWidgets('knapp über der Schwelle: Beschriftung über dem Feld', (
      tester,
    ) async {
      await pump(tester, textScale: 1.6);
      expect(
        tester.getRect(find.text('Gewicht')).bottom,
        lessThanOrEqualTo(
          tester.getRect(find.byKey(const ValueKey('field'))).top,
        ),
      );
    });
  });
}
