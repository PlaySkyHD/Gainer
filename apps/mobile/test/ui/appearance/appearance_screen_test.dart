import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/appearance/appearance_controller.dart';
import 'package:gainer_mobile/domain/models/appearance/appearance_settings.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/appearance/appearance_screen.dart';
import 'package:gainer_mobile/ui/features/appearance/color_world_panels.dart';

import '../core/kennung_finder.dart';
import '../core/real_fonts.dart';
import '../feedback_test_support.dart';

/// Seite „Darstellung“ (Spec 8.3): Kennung „ERSCHEINUNGSBILD“, Segment
/// „Automatisch | Hell | Dunkel“ mit Fußnote, ab Textgröße 1,5 drei Zeilen
/// mit Häkchen; darunter Kennung „FARBWELT“ mit drei Panels samt Vorschau,
/// ab Textgröße 1,3 mit der Vorschau über dem Text. Ein Tipp wirkt sofort
/// mit Auswahl-Haptik.
void main() {
  setUpAll(loadGainerFonts);

  Future<AppearanceController> pumpScreen(
    WidgetTester tester, {
    double textScale = 1,
    Size size = const Size(390, 844),
    bool highContrast = false,
    Brightness brightness = Brightness.light,
    AppearanceSettings initial = const AppearanceSettings(),
    GainerColorWorld world = GainerColorWorlds.standard,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    tester.platformDispatcher.platformBrightnessTestValue = brightness;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    if (highContrast) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(highContrast: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
    }
    final controller = AppearanceController.inMemory(initial);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      CupertinoApp(
        theme: GainerTheme.forWorld(
          world,
          brightness,
          highContrast: highContrast,
        ),
        builder: (context, child) =>
            GainerDesign(colorWorld: world, child: child!),
        home: AppearanceScreen(controller: controller),
      ),
    );
    await tester.pumpAndSettle();
    return controller;
  }

  Finder verticalList() => find
      .byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      )
      .first;

  Finder segment() => find.byType(GainerSegmentedControl<AppearanceMode>);

  Finder panel(String id) => find.byKey(ValueKey('color-world-$id'));

  Finder previewOf(String id) =>
      find.descendant(of: panel(id), matching: find.byType(ColorWorldPreview));

  group('Segment', () {
    testWidgets('ein Tipp wirkt sofort und gibt Auswahl-Haptik', (
      tester,
    ) async {
      final haptics = recordHaptics(tester);
      final controller = await pumpScreen(tester);

      await tester.tap(find.text('Dunkel'));
      await tester.pump();

      expect(controller.value.mode, AppearanceMode.dark);
      expect(
        tester.widget<GainerSegmentedControl<AppearanceMode>>(segment()).value,
        AppearanceMode.dark,
      );
      expect(haptics, [hapticSelection]);

      // Rückgängig ist ein Tipp auf die vorige Wahl.
      await tester.tap(find.text('Automatisch'));
      await tester.pump();
      expect(controller.value.mode, AppearanceMode.system);
    });

    testWidgets('VoiceOver: Überschrift, dann „Erscheinungsbild, Hell, '
        'ausgewählt“ als ein Element', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpScreen(
        tester,
        initial: const AppearanceSettings(mode: AppearanceMode.light),
      );

      expect(
        tester.getSemantics(find.bySemanticsLabel('Erscheinungsbild')),
        isSemantics(label: 'Erscheinungsbild', isHeader: true),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Erscheinungsbild, Hell')),
        isSemantics(
          label: 'Erscheinungsbild, Hell',
          isButton: true,
          isSelected: true,
          isInMutuallyExclusiveGroup: true,
          hasTapAction: true,
        ),
      );
      expect(
        tester.getSemantics(
          find.bySemanticsLabel('Erscheinungsbild, Automatisch'),
        ),
        isSemantics(
          label: 'Erscheinungsbild, Automatisch',
          isSelected: false,
          isInMutuallyExclusiveGroup: true,
        ),
      );
      handle.dispose();
    });
  });

  group('Ab Textgröße 1,5 drei Zeilen', () {
    Finder modeRow(AppearanceMode mode) =>
        find.byKey(ValueKey('appearance-mode-${mode.name}'));

    testWidgets('Häkchen an der gewählten Zeile, Tipp mit Haptik', (
      tester,
    ) async {
      final haptics = recordHaptics(tester);
      final controller = await pumpScreen(tester, textScale: 1.5);

      expect(segment(), findsNothing);
      final rows = [for (final mode in AppearanceMode.values) modeRow(mode)];
      expect(rows.map((row) => tester.widget<GainerListRow>(row).selected), [
        true,
        false,
        false,
      ]);

      await tester.tap(find.text('Hell'));
      await tester.pump();

      expect(controller.value.mode, AppearanceMode.light);
      expect(rows.map((row) => tester.widget<GainerListRow>(row).selected), [
        false,
        true,
        false,
      ]);
      expect(haptics, [hapticSelection]);
    });

    testWidgets('ein Tipp auf die gewählte Zeile tut nichts', (tester) async {
      final haptics = recordHaptics(tester);
      final controller = await pumpScreen(
        tester,
        textScale: 2,
        initial: const AppearanceSettings(mode: AppearanceMode.dark),
      );

      await tester.tap(find.text('Dunkel'));
      await tester.pump();

      expect(controller.value.mode, AppearanceMode.dark);
      expect(haptics, isEmpty);
    });

    testWidgets('VoiceOver liest die gewählte Zeile als „ausgewählt“', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpScreen(tester, textScale: 2);

      expect(
        tester.getSemantics(find.bySemanticsLabel('Automatisch')),
        isSemantics(label: 'Automatisch', isSelected: true),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Dunkel')),
        isSemantics(label: 'Dunkel', isSelected: false),
      );
      handle.dispose();
    });
  });

  group('Farbwelt', () {
    testWidgets('ein Tipp wählt die Welt sofort mit Auswahl-Haptik; die '
        'gewählte Welt erneut tippen tut nichts', (tester) async {
      final haptics = recordHaptics(tester);
      final controller = await pumpScreen(tester);

      await tester.scrollUntilVisible(
        panel('iris'),
        80,
        scrollable: verticalList(),
      );
      await tester.tap(panel('mitternacht'));
      await tester.pump();

      expect(controller.value.colorWorldId, 'mitternacht');
      expect(
        tester.widget<ColorWorldPanel>(panel('mitternacht')).selected,
        isTrue,
      );
      expect(tester.widget<ColorWorldPanel>(panel('signal')).selected, isFalse);
      expect(haptics, [hapticSelection]);

      await tester.tap(panel('mitternacht'));
      await tester.pump();
      expect(haptics, [hapticSelection]);

      // Rückgängig ist ein Tipp auf die vorige Wahl.
      await tester.tap(panel('signal'));
      await tester.pump();
      expect(controller.value.colorWorldId, 'signal');
      expect(haptics, [hapticSelection, hapticSelection]);
    });

    testWidgets('eine unbekannte gespeicherte Welt zeigt Graphit als gewählt', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        initial: const AppearanceSettings(colorWorldId: 'volt'),
      );

      expect(tester.widget<ColorWorldPanel>(panel('signal')).selected, isTrue);
    });

    testWidgets('VoiceOver: ein Element je Panel mit „ausgewählt“ in einer '
        'exklusiven Gruppe, die Vorschau schweigt', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpScreen(
        tester,
        initial: const AppearanceSettings(colorWorldId: 'mitternacht'),
      );
      await tester.scrollUntilVisible(
        panel('iris'),
        80,
        scrollable: verticalList(),
      );

      expect(
        tester.getSemantics(find.bySemanticsLabel('Farbwelt')),
        isSemantics(label: 'Farbwelt', isHeader: true),
      );
      for (final (label, selected) in [
        ('Graphit, Limette, Standard', false),
        ('Mitternacht, Mint auf Blau wie das App-Symbol', true),
        ('Iris, Lavendel', false),
      ]) {
        expect(
          tester.getSemantics(find.bySemanticsLabel(label)),
          isSemantics(
            label: label,
            isButton: true,
            isSelected: selected,
            isInMutuallyExclusiveGroup: true,
            hasTapAction: true,
          ),
          reason: label,
        );
      }
      // Name und Kurzbeschreibung stehen nicht noch einmal einzeln da.
      expect(find.bySemanticsLabel('Mitternacht'), findsNothing);
      expect(
        find.bySemanticsLabel('Mint auf Blau wie das App-Symbol'),
        findsNothing,
      );
      handle.dispose();
    });

    group('gespeichertes „mint“ (R5 B.6)', () {
      for (final (label, settings) in [
        ('im Speicher', const AppearanceSettings(colorWorldId: 'mint')),
        (
          'aus der Datei',
          AppearanceSettings.fromJson(const {
            'mode': 'system',
            'colorWorldId': 'mint',
          }),
        ),
      ]) {
        testWidgets('zeigt Mitternacht als gewählt ($label)', (tester) async {
          final handle = tester.ensureSemantics();
          await pumpScreen(tester, initial: settings);
          await tester.scrollUntilVisible(
            panel('iris'),
            80,
            scrollable: verticalList(),
          );

          for (final id in ['signal', 'mitternacht', 'iris']) {
            expect(
              tester.widget<ColorWorldPanel>(panel(id)).selected,
              id == 'mitternacht',
              reason: id,
            );
          }
          expect(
            tester.getSemantics(
              find.bySemanticsLabel(
                'Mitternacht, Mint auf Blau wie das App-Symbol',
              ),
            ),
            isSemantics(
              label: 'Mitternacht, Mint auf Blau wie das App-Symbol',
              isButton: true,
              isSelected: true,
              isInMutuallyExclusiveGroup: true,
              hasTapAction: true,
            ),
          );
          handle.dispose();
        });
      }

      testWidgets('ein Tipp auf Mitternacht tut nichts, Graphit wählt um', (
        tester,
      ) async {
        final haptics = recordHaptics(tester);
        final controller = await pumpScreen(
          tester,
          initial: const AppearanceSettings(colorWorldId: 'mint'),
        );
        await tester.scrollUntilVisible(
          panel('iris'),
          80,
          scrollable: verticalList(),
        );

        await tester.tap(panel('mitternacht'));
        await tester.pump();
        expect(haptics, isEmpty);

        await tester.tap(panel('signal'));
        await tester.pump();
        expect(controller.value.colorWorldId, 'signal');
        expect(haptics, [hapticSelection]);
      });
    });
  });

  group('Stapelschwelle der Farbwelt-Panels (1,3)', () {
    for (final (scale, stacked) in [(1.2, false), (1.3, true), (2.0, true)]) {
      testWidgets('bei Textgröße $scale steht die Vorschau '
          '${stacked ? 'über' : 'neben'} dem Text', (tester) async {
        await pumpScreen(tester, textScale: scale, size: const Size(320, 568));
        final name = find.descendant(
          of: panel('mitternacht'),
          matching: find.text('Mitternacht'),
        );
        await tester.scrollUntilVisible(name, 80, scrollable: verticalList());
        await tester.scrollUntilVisible(
          previewOf('mitternacht'),
          -80,
          scrollable: verticalList(),
        );

        final preview = tester.getRect(previewOf('mitternacht'));
        final text = tester.getRect(name);
        if (stacked) {
          expect(preview.bottom, lessThanOrEqualTo(text.top));
        } else {
          expect(preview.right, lessThanOrEqualTo(text.left));
        }
      });
    }
  });

  group('Überlauf auf 320 pt mit echten Schriften', () {
    for (final scale in [1.2, 2.0]) {
      testWidgets('bei Textgröße $scale', (tester) async {
        await pumpScreen(tester, textScale: scale, size: const Size(320, 568));

        final lines = <Finder>[
          findKennung('Erscheinungsbild'),
          if (scale < 1.5) segment() else find.text('Automatisch'),
          if (scale >= 1.5) find.text('Dunkel'),
          find.text('Automatisch folgt der Einstellung von iOS.'),
          findKennung('Farbwelt'),
          for (final id in ['signal', 'mitternacht', 'iris']) ...[
            previewOf(id),
            find.descendant(
              of: panel(id),
              matching: find.byType(ColorWorldSelectionSquare),
            ),
          ],
          find.text('Limette · Standard'),
          find.text('Mint auf Blau wie das App-Symbol'),
          find.text('Lavendel'),
          find.textContaining('Kontrast erhöhen'),
          find.textContaining('Widgets und Live Activity'),
        ];
        for (final line in lines) {
          await tester.scrollUntilVisible(line, 80, scrollable: verticalList());
          expect(line, findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      });
    }
  });
}
