import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/appearance/appearance_controller.dart';
import 'package:gainer_mobile/domain/models/appearance/appearance_settings.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/appearance/appearance_screen.dart';
import 'package:gainer_mobile/ui/features/appearance/color_world_panels.dart';
import 'package:gainer_mobile/ui/features/training/contrast_tones.dart';

import '../core/kennung_finder.dart';
import '../core/real_fonts.dart';
import '../core/signal_budget.dart';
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
    testWidgets('zeigt Kennung, drei Wahlen und die Fußnoten', (tester) async {
      await pumpScreen(tester);

      expect(find.text('Darstellung'), findsWidgets);
      expect(findKennung('Erscheinungsbild'), findsOneWidget);
      expect(segment(), findsOneWidget);
      for (final label in ['Automatisch', 'Hell', 'Dunkel']) {
        expect(find.text(label), findsOneWidget);
      }
      expect(
        find.text('Automatisch folgt der Einstellung von iOS.'),
        findsOneWidget,
      );
      expect(
        find.text(
          '‚Kontrast erhöhen‘ und Textgröße folgen den '
          'iOS-Bedienungshilfen.',
        ),
        findsOneWidget,
      );
      expect(
        tester.widget<GainerSegmentedControl<AppearanceMode>>(segment()).value,
        AppearanceMode.system,
      );
    });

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
    testWidgets('Kennung, drei Panels mit Name und Kurzbeschreibung, '
        'Hinweis zu Widgets', (tester) async {
      await pumpScreen(tester);

      await tester.scrollUntilVisible(
        panel('iris'),
        80,
        scrollable: verticalList(),
      );
      expect(findKennung('Farbwelt'), findsOneWidget);
      for (final (id, name, summary) in [
        ('signal', 'Graphit', 'Limette · Standard'),
        ('mitternacht', 'Mitternacht', 'Mint auf Blau wie das App-Symbol'),
        ('iris', 'Iris', 'Lavendel'),
      ]) {
        expect(
          find.descendant(of: panel(id), matching: find.text(name)),
          findsOneWidget,
        );
        expect(
          find.descendant(of: panel(id), matching: find.text(summary)),
          findsOneWidget,
        );
        expect(previewOf(id), findsOneWidget);
        // Ganz tippbar und mindestens 88 pt hoch.
        expect(tester.getSize(panel(id)).height, greaterThanOrEqualTo(88));
      }
      // Reihenfolge wie in der Registry.
      expect(
        tester.getTopLeft(panel('signal')).dy,
        lessThan(tester.getTopLeft(panel('mitternacht')).dy),
      );
      expect(
        tester.getTopLeft(panel('mitternacht')).dy,
        lessThan(tester.getTopLeft(panel('iris')).dy),
      );
      expect(
        tester.getTopLeft(findKennung('Farbwelt')).dy,
        lessThan(tester.getTopLeft(panel('signal')).dy),
      );
      expect(
        tester.getTopLeft(segment()).dy,
        lessThan(tester.getTopLeft(findKennung('Farbwelt')).dy),
      );
      await tester.scrollUntilVisible(
        find.text(
          'Widgets und Live Activity zeigen immer die Farbwelt Graphit.',
        ),
        80,
        scrollable: verticalList(),
      );
    });

    testWidgets('das gewählte Panel trägt Kante in Textfarbe und ein '
        'Auswahlquadrat als Umkehrung', (tester) async {
      await pumpScreen(
        tester,
        initial: const AppearanceSettings(colorWorldId: 'mitternacht'),
      );
      const colors = GainerColors.light;

      for (final id in ['signal', 'mitternacht', 'iris']) {
        final selected = id == 'mitternacht';
        expect(
          tester.widget<ColorWorldPanel>(panel(id)).selected,
          selected,
          reason: id,
        );
        final border = _selectionBorder(tester, panel(id));
        expect(border?.top.color, selected ? colors.primaryText : null);
        expect(border?.top.width, selected ? 1.5 : null);
        final check = find.descendant(
          of: panel(id),
          matching: find.byWidgetPredicate(
            (w) => w is GainerGlyphIcon && w.glyph == GainerGlyph.squareCheck,
          ),
        );
        // Die Vorschau zeigt je Hälfte ein Haken-Quadrat; das Auswahlquadrat
        // hat nur das gewählte Panel.
        final squares = tester
            .widgetList<GainerGlyphIcon>(check)
            .where((icon) => icon.color == colors.onAccent);
        expect(squares, hasLength(selected ? 1 : 0), reason: id);
      }
    });

    // Einzelauswahl (Council R4 S11): Leere Kästchen lasen sich als
    // Mehrfachauswahl. Nicht gewählte Welten zeigen rechts nichts, der Platz
    // bleibt aber frei, damit Name und Beschreibung beim Wechsel nicht
    // springen.
    testWidgets('nicht gewählte Welten zeigen kein leeres Kästchen', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        initial: const AppearanceSettings(colorWorldId: 'mitternacht'),
      );

      for (final id in ['signal', 'mitternacht', 'iris']) {
        final selected = id == 'mitternacht';
        final square = find.descendant(
          of: panel(id),
          matching: find.byType(ColorWorldSelectionSquare),
        );
        expect(square, findsOneWidget, reason: id);
        expect(
          tester.getSize(square),
          const Size.square(ColorWorldSelectionSquare.size),
          reason: id,
        );
        final drawn = tester.widgetList<DecoratedBox>(
          find.descendant(of: square, matching: find.byType(DecoratedBox)),
        );
        expect(drawn, hasLength(selected ? 1 : 0), reason: id);
      }
    });

    // Spec 8.3 gilt weiter: R5 D.7 nennt das Farbwelt-Panel nicht, seine
    // Kante bleibt in jeder Welt die Textfarbe.
    for (final (brightness, highContrast) in [
      (Brightness.dark, false),
      (Brightness.light, false),
      (Brightness.dark, true),
      (Brightness.light, true),
    ]) {
      testWidgets('Mitternacht ${brightness.name}'
          '${highContrast ? ' HC' : ''}: Kante des gewählten Panels in '
          'Textfarbe', (tester) async {
        await pumpScreen(
          tester,
          brightness: brightness,
          highContrast: highContrast,
          world: GainerColorWorlds.mitternacht,
          initial: const AppearanceSettings(colorWorldId: 'mitternacht'),
        );
        final colors = GainerDesign.colorsOf(
          tester.element(panel('mitternacht')),
        );

        expect(
          _selectionBorder(tester, panel('mitternacht'))?.top.color,
          colors.primaryText,
        );
        // Die Kante hält 3:1 gegen das Panel und die Seite.
        expect(
          contrastRatio(colors.primaryText, colors.surface),
          greaterThanOrEqualTo(3),
        );
        expect(
          contrastRatio(colors.primaryText, colors.background),
          greaterThanOrEqualTo(3),
        );
      });
    }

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

    group('Vorschau', () {
      /// Rollen in der dunklen und der hellen Hälfte der Vorschau von [id].
      (GainerColors, GainerColors) halves(WidgetTester tester, String id) {
        final arcs = find.descendant(
          of: previewOf(id),
          matching: find.byType(ColorWorldMiniArc),
        );
        expect(arcs, findsNWidgets(2));
        return (
          GainerDesign.colorsOf(tester.element(arcs.first)),
          GainerDesign.colorsOf(tester.element(arcs.last)),
        );
      }

      testWidgets('zeigt jede Welt in Dunkel und Hell, unabhängig von der '
          'App', (tester) async {
        await pumpScreen(tester, brightness: Brightness.dark);
        await tester.scrollUntilVisible(
          panel('iris'),
          80,
          scrollable: verticalList(),
        );

        for (final world in GainerColorWorlds.all) {
          final (dark, light) = halves(tester, world.id);
          expect(dark, same(world.palettes(Brightness.dark).page));
          expect(light, same(world.palettes(Brightness.light).page));
        }
        expect(tester.getSize(previewOf('mitternacht')), const Size(104, 64));
      });

      testWidgets('mit „Kontrast erhöhen“ die HC-Paletten', (tester) async {
        await pumpScreen(tester, highContrast: true);
        await tester.scrollUntilVisible(
          panel('iris'),
          80,
          scrollable: verticalList(),
        );

        final (dark, light) = halves(tester, 'iris');
        expect(dark.signal, const Color(0xFFD2C4FF));
        expect(light.signal, const Color(0xFFD2C4FF));
        expect(
          dark,
          same(
            GainerColorWorlds.iris
                .palettes(Brightness.dark, highContrast: true)
                .page,
          ),
        );
      });

      // R5 D.9: je Hälfte Signaltaste 40 × 20, Mini-Bogen (28, Band 3,
      // 270°, 60 %), drei Farbmarken 4 × 4 und erledigtes Haken-Quadrat 12.
      testWidgets('jede Hälfte zeigt Taste, Mini-Bogen, drei Farbmarken und '
          'Haken', (tester) async {
        await pumpScreen(tester);
        await tester.scrollUntilVisible(
          panel('iris'),
          80,
          scrollable: verticalList(),
        );

        for (final world in GainerColorWorlds.all) {
          Finder inPreview(Key key) => find.descendant(
            of: previewOf(world.id),
            matching: find.byKey(key),
          );
          final keys = inPreview(ColorWorldPreview.keyKey);
          final arcs = inPreview(ColorWorldPreview.arcKey);
          final checks = inPreview(ColorWorldPreview.checkKey);
          expect(keys, findsNWidgets(2), reason: world.id);
          expect(arcs, findsNWidgets(2), reason: world.id);
          expect(checks, findsNWidgets(2), reason: world.id);
          for (var half = 0; half < 2; half++) {
            expect(tester.getSize(keys.at(half)), const Size(40, 20));
            expect(tester.getSize(arcs.at(half)), const Size.square(28));
            expect(tester.getSize(checks.at(half)), const Size.square(12));
            final colors = GainerDesign.colorsOf(tester.element(arcs.at(half)));
            final arc = tester.widget<ColorWorldMiniArc>(
              find.descendant(
                of: arcs.at(half),
                matching: find.byType(ColorWorldMiniArc),
              ),
            );
            expect(arc.progress, 0.6);
            // Farbmarken in fester Reihenfolge Protein, Kohlenhydrate, Fett.
            final rows = inPreview(ColorWorldPreview.macrosKey);
            expect(rows, findsNWidgets(2), reason: world.id);
            final marks = find.descendant(
              of: rows.at(half),
              matching: find.byType(DecoratedBox),
            );
            expect(marks, findsNWidgets(3), reason: world.id);
            expect(
              [
                for (var i = 0; i < 3; i++)
                  _fill(tester.widget<DecoratedBox>(marks.at(i))),
              ],
              [colors.protein, colors.carbohydrate, colors.fat],
            );
            for (var i = 0; i < 3; i++) {
              expect(tester.getSize(marks.at(i)), const Size.square(4));
            }
          }
        }
      });

      testWidgets('der Mini-Bogen trägt den Verlauf nur in Mitternacht '
          'dunkel', (tester) async {
        await pumpScreen(tester);
        await tester.scrollUntilVisible(
          panel('iris'),
          80,
          scrollable: verticalList(),
        );

        for (final world in GainerColorWorlds.all) {
          final arcs = find.descendant(
            of: previewOf(world.id),
            matching: find.byType(ColorWorldMiniArc),
          );
          final (dark, light) = (arcs.first, arcs.last);
          final shaded = world == GainerColorWorlds.mitternacht;
          expect(_arcShaders(tester, dark), shaded ? 1 : 0, reason: world.id);
          expect(_arcShaders(tester, light), 0, reason: world.id);
        }
      });

      testWidgets('kein Glow auf der Seite, auch in Mitternacht dunkel', (
        tester,
      ) async {
        await pumpScreen(
          tester,
          brightness: Brightness.dark,
          world: GainerColorWorlds.mitternacht,
          initial: const AppearanceSettings(colorWorldId: 'mitternacht'),
        );
        expect(countGlows(tester), 0);
        await tester.scrollUntilVisible(
          panel('iris'),
          80,
          scrollable: verticalList(),
        );
        expect(countGlows(tester), 0);
        expect(countSignalSurfaces(tester).keys, 0);
      });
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
    for (final scale in [1.2, 1.4, 2.0]) {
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

  testWidgets('keine Signaltaste: Signal steht nur in den Vorschauen', (
    tester,
  ) async {
    await pumpScreen(tester);
    await tester.scrollUntilVisible(
      panel('iris'),
      80,
      scrollable: verticalList(),
    );

    final budget = countSignalSurfaces(tester);
    expect(budget.keys, 0);
    final surfaces = find.byType(GainerSignalSurface);
    final inPreviews = find.descendant(
      of: find.byType(ColorWorldPreview),
      matching: surfaces,
    );
    // Der Mini-Bogen ist Fortschritt wie der echte Kalorienbogen.
    expect(inPreviews, findsWidgets);
    expect(surfaces.evaluate().length, inPreviews.evaluate().length);
    for (final element in inPreviews.evaluate()) {
      expect(
        (element.widget as GainerSignalSurface).kind,
        GainerSignalKind.progress,
      );
    }
  });
}

/// Kontur des Panels [panel] in Textfarbe, falls es gewählt ist.
Border? _selectionBorder(WidgetTester tester, Finder panel) {
  final boxes = tester.widgetList<DecoratedBox>(
    find.descendant(of: panel, matching: find.byType(DecoratedBox)),
  );
  for (final box in boxes) {
    final decoration = box.decoration;
    if (box.position == DecorationPosition.foreground &&
        decoration is BoxDecoration &&
        decoration.border is Border &&
        (decoration.border! as Border).top.width == 1.5) {
      return decoration.border! as Border;
    }
  }
  return null;
}

/// Füllfarbe einer Farbmarke.
Color? _fill(DecoratedBox box) => switch (box.decoration) {
  BoxDecoration(:final color) => color,
  _ => null,
};

/// Bögen mit Verlauf (Shader statt Farbe), die der Mini-Bogen unter [arc]
/// zeichnet.
int _arcShaders(WidgetTester tester, Finder arc) {
  final finder = find.descendant(of: arc, matching: find.byType(CustomPaint));
  final paint = tester.widget<CustomPaint>(finder.first);
  final canvas = TestRecordingCanvas();
  paint.painter!.paint(canvas, tester.getSize(finder.first));
  return canvas.invocations
      .where(
        (call) =>
            call.invocation.memberName == #drawArc &&
            (call.invocation.positionalArguments[4] as Paint).shader != null,
      )
      .length;
}
