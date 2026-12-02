import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/appearance/appearance_controller.dart';
import 'package:gainer_mobile/domain/models/appearance/appearance_settings.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/appearance/appearance_screen.dart';

import '../core/kennung_finder.dart';
import '../core/real_fonts.dart';
import '../core/signal_budget.dart';
import '../feedback_test_support.dart';

/// Seite „Darstellung“ (Spec 8.3): Kennung „ERSCHEINUNGSBILD“, Segment
/// „Automatisch | Hell | Dunkel“ mit Fußnote, ab Textgröße 1,5 drei Zeilen
/// mit Häkchen, ein Tipp wirkt sofort mit Auswahl-Haptik.
void main() {
  setUpAll(loadGainerFonts);

  Future<AppearanceController> pumpScreen(
    WidgetTester tester, {
    double textScale = 1,
    Size size = const Size(390, 844),
    AppearanceSettings initial = const AppearanceSettings(),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final controller = AppearanceController.inMemory(initial);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      CupertinoApp(
        theme: GainerTheme.light,
        builder: (context, child) => GainerDesign(child: child!),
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

    testWidgets('VoiceOver: Überschrift, dann die Wahl mit „ausgewählt“ '
        'in einer exklusiven Gruppe', (tester) async {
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
        tester.getSemantics(find.bySemanticsLabel('Hell')),
        isSemantics(
          label: 'Hell',
          isButton: true,
          isSelected: true,
          isInMutuallyExclusiveGroup: true,
          hasTapAction: true,
        ),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Automatisch')),
        isSemantics(
          label: 'Automatisch',
          isSelected: false,
          isInMutuallyExclusiveGroup: true,
        ),
      );
      handle.dispose();
    });
  });

  group('Ab Textgröße 1,5 drei Zeilen', () {
    testWidgets('Häkchen an der gewählten Zeile, Tipp mit Haptik', (
      tester,
    ) async {
      final haptics = recordHaptics(tester);
      final controller = await pumpScreen(tester, textScale: 1.5);

      expect(segment(), findsNothing);
      final rows = find.byType(GainerListRow);
      expect(rows, findsNWidgets(3));
      expect(
        tester.widgetList<GainerListRow>(rows).map((row) => row.selected),
        [true, false, false],
      );

      await tester.tap(find.text('Hell'));
      await tester.pump();

      expect(controller.value.mode, AppearanceMode.light);
      expect(
        tester.widgetList<GainerListRow>(rows).map((row) => row.selected),
        [false, true, false],
      );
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

  group('Überlauf auf 320 pt mit echten Schriften', () {
    for (final scale in [1.4, 2.0]) {
      testWidgets('bei Textgröße $scale', (tester) async {
        await pumpScreen(tester, textScale: scale, size: const Size(320, 568));

        final lines = <Finder>[
          findKennung('Erscheinungsbild'),
          if (scale < 1.5) segment() else find.text('Automatisch'),
          if (scale >= 1.5) find.text('Dunkel'),
          find.text('Automatisch folgt der Einstellung von iOS.'),
          find.textContaining('Kontrast erhöhen'),
        ];
        for (final line in lines) {
          await tester.scrollUntilVisible(line, 80, scrollable: verticalList());
          expect(line, findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      });
    }
  });

  testWidgets('kein Signal: Die Seite hat keine Hauptaktion', (tester) async {
    await pumpScreen(tester);

    expect(countSignalSurfaces(tester).groups, 0);
  });
}
