import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import 'component_harness.dart';

/// Goldens des Kalorienbogens (R5 D.1); die Ernährungszusammenfassung zeigt
/// `display_summary` in `components_display_golden_test.dart`. Eigene Datei
/// ohne `loadGainerFonts`: Echte Schriften bleiben nach dem Laden für die
/// ganze Datei aktiv und würden die Goldens je nach Auswahl der Tests
/// verschieden rendern.
void main() {
  // Bogen teilweise gefüllt, über Ziel (Warnung) und mit Verlauf im Stil
  // „Tiefe“; leer und voll unterscheiden sich davon nur im Füllstand.
  for (final (progress, suffix, world, brightness) in [
    (0.527, 'light', GainerColorWorlds.signal, Brightness.light),
    (1.13, 'light', GainerColorWorlds.signal, Brightness.light),
    (0.527, 'mitternacht_dark', GainerColorWorlds.mitternacht, Brightness.dark),
  ]) {
    final name = 'gainer_calorie_arc_${(progress * 1000).round()}';
    testWidgets('$name $suffix', (tester) async {
      tester.view.physicalSize = const Size(240, 220);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final boundary = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: componentHarness(
            world: world,
            brightness: brightness,
            child: Align(
              alignment: Alignment.topLeft,
              child: GainerCalorieArc(progress: progress, semanticsLabel: 'x'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byKey(boundary),
        matchesGoldenFile('goldens/${name}_$suffix.png'),
      );
    }, tags: ['golden']);
  }
}
