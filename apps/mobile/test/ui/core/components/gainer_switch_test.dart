import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';

import '../theme/color_math.dart';
import '../theme/palette_cases.dart';
import 'component_harness.dart';

CupertinoSwitch _switch(WidgetTester tester) =>
    tester.widget<CupertinoSwitch>(find.byType(CupertinoSwitch));

void main() {
  testWidgets('an ist eine Umkehrung, aus ein Feld; nie Signal', (
    tester,
  ) async {
    for (final brightness in Brightness.values) {
      await tester.pumpWidget(
        componentHarness(
          brightness: brightness,
          child: GainerSwitch(value: true, onChanged: (_) {}),
        ),
      );
      final colors = GainerColors.forBrightness(brightness);
      final on = _switch(tester);
      expect(on.activeTrackColor, colors.accent);
      expect(on.thumbColor, colors.onAccent);
      expect(on.inactiveTrackColor, colors.elevatedSurface);
      expect(on.inactiveThumbColor, colors.control);
      expect(on.onLabelColor, colors.onAccent);
      expect(on.offLabelColor, colors.secondaryText);
      for (final color in [on.activeTrackColor, on.thumbColor]) {
        expect(color, isNot(colors.signal));
      }
      // Ohne „Kontrast erhöhen“ ist die Kontur unsichtbar.
      expect(on.trackOutlineColor?.resolve({}), colors.fieldBorder);
      expect(colors.fieldBorder.a, 0);
    }
  });

  testWidgets('mit „Kontrast erhöhen“ trägt die Spur aus eine Kontur', (
    tester,
  ) async {
    await tester.pumpWidget(
      componentHarness(
        highContrast: true,
        child: GainerSwitch(value: false, onChanged: (_) {}),
      ),
    );
    final outline = _switch(tester).trackOutlineColor;
    expect(outline?.resolve({}), GainerColors.lightHighContrast.fieldBorder);
    expect(_switch(tester).trackOutlineWidth?.resolve({}), 1);
  });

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
    expect(_switch(tester).onLabelColor, GainerColors.light.onAccent);
  });

  group('Kontrast des Schalters in allen Welten und Paletten', () {
    for (final world in GainerColorWorlds.all) {
      for (final palette in paletteCases(world)) {
        test('${world.id}/${palette.name}', () {
          final colors = palette.colors;
          // An: Spur gegen die Seite (Spec 6.2) und das Panel, Knopf auf
          // der Spur.
          expect(
            contrast(colors.accent, colors.background),
            greaterThanOrEqualTo(15),
          );
          expect(
            contrast(colors.accent, colors.surface),
            greaterThanOrEqualTo(7),
          );
          expect(
            contrast(colors.onAccent, colors.accent),
            greaterThanOrEqualTo(palette.highContrast ? 7 : 4.5),
          );
          // Aus: Knopf in Steuerfarbe auf der Feldspur, Beschriftung lesbar.
          expect(
            contrast(colors.control, colors.elevatedSurface),
            greaterThanOrEqualTo(3),
          );
          expect(
            contrast(colors.secondaryText, colors.elevatedSurface),
            greaterThanOrEqualTo(4.5),
          );
          if (palette.highContrast) {
            for (final page in [colors.background, colors.surface]) {
              expect(
                contrast(colors.fieldBorder, page),
                greaterThanOrEqualTo(3),
              );
            }
          }
        });
      }
    }
  });
}
