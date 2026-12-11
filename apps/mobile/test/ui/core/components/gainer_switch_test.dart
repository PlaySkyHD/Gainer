import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';

import '../theme/color_math.dart';
import '../theme/palette_cases.dart';
import 'component_harness.dart';

void main() {
  testWidgets('VoiceOver liest den Zustand „ein“ bzw. „aus“', (tester) async {
    final semantics = tester.ensureSemantics();
    var value = false;
    await tester.pumpWidget(
      componentHarness(
        child: StatefulBuilder(
          builder: (context, setState) => GainerSwitch(
            value: value,
            onChanged: (next) => setState(() => value = next),
          ),
        ),
      ),
    );
    expect(
      tester.getSemantics(find.byType(CupertinoSwitch)),
      isSemantics(hasToggledState: true, isToggled: false, hasTapAction: true),
    );
    await tester.tap(find.byType(GainerSwitch));
    await tester.pumpAndSettle();
    expect(value, isTrue);
    expect(
      tester.getSemantics(find.byType(CupertinoSwitch)),
      isSemantics(hasToggledState: true, isToggled: true, hasTapAction: true),
    );
    semantics.dispose();
  });

  testWidgets('Ein/Aus-Beschriftungen aus den Bedienungshilfen erscheinen', (
    tester,
  ) async {
    await tester.pumpWidget(
      componentHarness(
        child: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(onOffSwitchLabels: true),
            child: GainerSwitch(value: true, onChanged: (_) {}),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  test('Kontrast des Schalters in allen Welten und Paletten', () {
    for (final (world, palette) in allPaletteCases()) {
      final name = '${world.id}/${palette.name}';
      final colors = palette.colors;
      // An: Spur gegen die Seite (Spec 6.2) und das Panel, Knopf auf
      // der Spur.
      expect(
        contrast(colors.accent, colors.background),
        greaterThanOrEqualTo(15),
        reason: name,
      );
      expect(
        contrast(colors.accent, colors.surface),
        greaterThanOrEqualTo(7),
        reason: name,
      );
      expect(
        contrast(colors.onAccent, colors.accent),
        greaterThanOrEqualTo(palette.highContrast ? 7 : 4.5),
        reason: name,
      );
      // Aus: Knopf in Steuerfarbe auf der Feldspur, Beschriftung lesbar.
      expect(
        contrast(colors.control, colors.elevatedSurface),
        greaterThanOrEqualTo(3),
        reason: name,
      );
      expect(
        contrast(colors.secondaryText, colors.elevatedSurface),
        greaterThanOrEqualTo(4.5),
        reason: name,
      );
      if (palette.highContrast) {
        for (final page in [colors.background, colors.surface]) {
          expect(
            contrast(colors.fieldBorder, page),
            greaterThanOrEqualTo(3),
            reason: name,
          );
        }
      }
    }
  });
}
