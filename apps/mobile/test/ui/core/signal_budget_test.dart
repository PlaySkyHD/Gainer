// Selbsttest der Signal-Zählung (Spec 12.1, Punkt 4), auf die sich die
// Signal-Tests der Bereichspakete verlassen.
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';

import 'components/component_harness.dart';
import 'signal_budget.dart';

Widget _surface(GainerSignalKind kind, {Object? group, double height = 40}) =>
    GainerSignalSurface(
      kind: kind,
      group: group,
      child: SizedBox(height: height, width: 40),
    );

void main() {
  testWidgets('Flächen mit gleichem group zählen einmal', (tester) async {
    await tester.pumpWidget(
      componentHarness(
        child: Column(
          children: [
            // Vier erledigte Haken einer Übung und der aktuelle Satz.
            for (var i = 0; i < 4; i++)
              _surface(GainerSignalKind.running, group: 'sets-a', height: 20),
            _surface(GainerSignalKind.running, height: 20),
            _surface(GainerSignalKind.progress, height: 20),
          ],
        ),
      ),
    );
    final budget = countSignalSurfaces(tester);
    expect(budget.running, 2);
    expect(budget.progress, 1);
    expect(budget.keys, 0);
    expect(budget.groups, 3);
  });

  testWidgets('Flächen außerhalb des Bilds zählen nicht', (tester) async {
    await tester.pumpWidget(
      componentHarness(
        // Ein nicht fauler Scroll-Inhalt baut auch die zweite Taste unter
        // dem Bild; Listen mit `cacheExtent` ebenso.
        child: SingleChildScrollView(
          child: Column(
            children: [
              _surface(GainerSignalKind.key),
              const SizedBox(height: 2000),
              _surface(GainerSignalKind.key),
            ],
          ),
        ),
      ),
    );
    expect(
      find.byType(GainerSignalSurface, skipOffstage: false),
      findsNWidgets(2),
    );
    expect(countSignalSurfaces(tester).keys, 1);

    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -2000),
    );
    await tester.pumpAndSettle();
    // Jetzt ist nur die zweite Taste im Bild.
    expect(countSignalSurfaces(tester).keys, 1);
  });

  testWidgets('echte Bausteine: gefüllte Taste und Leitskala', (tester) async {
    await tester.pumpWidget(
      componentHarness(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GainerPillButton(label: 'Sichern', onPressed: () {}),
            const GainerScale(
              progress: 0.5,
              semanticsLabel: '1.200 von 2.400 Kilokalorien',
            ),
            // Tonal ist keine Signalfläche.
            GainerPillButton(
              label: 'Abbrechen',
              variant: GainerPillVariant.tonal,
              onPressed: () {},
            ),
          ],
        ),
      ),
    );
    final budget = countSignalSurfaces(tester);
    expect(budget.keys, 1);
    expect(budget.progress, 1);
    expectSignalBudget(tester);
  });
}
