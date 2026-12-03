import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import 'component_harness.dart';

/// Goldens von Kalorienbogen und Ernährungszusammenfassung (R5 D.1, D.2).
/// Eigene Datei ohne `loadGainerFonts`: Echte Schriften bleiben nach dem
/// Laden für die ganze Datei aktiv und würden die Goldens je nach Auswahl
/// der Tests verschieden rendern.
void main() {
  const macros = [
    GainerMacroValue(
      name: 'Protein',
      value: '105 / 165 g',
      target: 105 / 165,
      remaining: 'noch 60 g',
    ),
    GainerMacroValue(
      name: 'Kohlenhydrate',
      value: '161 / 260 g',
      target: 161 / 260,
      remaining: 'noch 99 g',
    ),
    GainerMacroValue(
      name: 'Fett',
      value: '87 / 75 g',
      target: 87 / 75,
      exceeded: true,
      remaining: '12 g über Ziel',
    ),
  ];

  expectR5GoldenVariants(
    'gainer_nutrition_summary',
    () => const SingleChildScrollView(
      child: GainerCard(
        child: GainerNutritionSummary(
          eaten: '1.264',
          target: '2.400',
          remaining: '1.136',
          progress: 0.527,
          macros: macros,
          secondary: 'Salz 2,1 / 6 g',
        ),
      ),
    ),
    size: const Size(393, 520),
  );

  for (final progress in [0.0, 0.527, 1.0, 1.13]) {
    final name = 'gainer_calorie_arc_${(progress * 1000).round()}';
    for (final variant in [
      (
        suffix: 'light',
        world: GainerColorWorlds.signal,
        brightness: Brightness.light,
      ),
      (
        suffix: 'dark',
        world: GainerColorWorlds.signal,
        brightness: Brightness.dark,
      ),
      (
        suffix: 'mitternacht_dark',
        world: GainerColorWorlds.mitternacht,
        brightness: Brightness.dark,
      ),
    ]) {
      testWidgets('$name ${variant.suffix}', (tester) async {
        tester.view.physicalSize = const Size(240, 220);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final boundary = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: componentHarness(
              world: variant.world,
              brightness: variant.brightness,
              child: Align(
                alignment: Alignment.topLeft,
                child: GainerCalorieArc(
                  progress: progress,
                  semanticsLabel: 'x',
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await expectLater(
          find.byKey(boundary),
          matchesGoldenFile('goldens/${name}_${variant.suffix}.png'),
        );
      }, tags: ['golden']);
    }
  }
}
