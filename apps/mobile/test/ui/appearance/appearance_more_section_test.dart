import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/appearance/appearance_controller.dart';
import 'package:gainer_mobile/domain/models/appearance/appearance_settings.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/appearance/appearance_more_section.dart';
import 'package:gainer_mobile/ui/features/appearance/appearance_scope.dart';
import 'package:gainer_mobile/ui/features/appearance/appearance_screen.dart';

import '../../../integration_test/ui_design_fixture.dart'
    show createUiDesignFixture;
import '../core/kennung_finder.dart';
import '../core/real_fonts.dart';

/// Gruppe „App“ in Mehr (Spec 8.3, 9.6): Zeile „Darstellung“ mit Symbol,
/// aktueller Wahl als Wert („Signal · Automatisch“) und Chevron; sie öffnet
/// die Seite „Darstellung“.
void main() {
  setUpAll(loadGainerFonts);

  Finder row() => find.byKey(const ValueKey('more-appearance'));

  Future<void> pumpSection(
    WidgetTester tester, {
    AppearanceController? controller,
  }) async {
    const section = Center(child: AppearanceMoreSection());
    await tester.pumpWidget(
      CupertinoApp(
        theme: GainerTheme.light,
        builder: (context, child) => GainerDesign(child: child!),
        home: CupertinoPageScaffold(
          child: controller == null
              ? section
              : AppearanceScope(controller: controller, child: section),
        ),
      ),
    );
  }

  testWidgets('Kopf „APP“, Zeile mit Symbol, Wert und Chevron', (tester) async {
    final controller = AppearanceController.inMemory();
    addTearDown(controller.dispose);

    await pumpSection(tester, controller: controller);

    expect(findKennung('App'), findsOneWidget);
    final listRow = tester.widget<GainerListRow>(row());
    expect(listRow.title, 'Darstellung');
    expect(listRow.leadingIcon, CupertinoIcons.circle_lefthalf_fill);
    expect(listRow.value, 'Signal · Automatisch');
    expect(listRow.showChevron, isTrue);
  });

  testWidgets('der Wert folgt der Wahl', (tester) async {
    final controller = AppearanceController.inMemory();
    addTearDown(controller.dispose);
    await pumpSection(tester, controller: controller);

    await controller.setMode(AppearanceMode.dark);
    await tester.pump();
    expect(tester.widget<GainerListRow>(row()).value, 'Signal · Dunkel');

    await controller.setColorWorld('mint');
    await tester.pump();
    expect(tester.widget<GainerListRow>(row()).value, 'Mint · Dunkel');

    await controller.setMode(AppearanceMode.light);
    await controller.setColorWorld('iris');
    await tester.pump();
    expect(tester.widget<GainerListRow>(row()).value, 'Iris · Hell');
  });

  group('Wert neben oder unter dem Titel', () {
    /// Zeile wie in Mehr: Seitenrand 16 pt, Breite [width], Textgröße
    /// [scale], echte Schriften.
    Future<void> pumpInMore(
      WidgetTester tester, {
      required double width,
      required double scale,
    }) async {
      tester.view.physicalSize = Size(width, 700);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final controller = AppearanceController.inMemory(
        const AppearanceSettings(colorWorldId: 'mint'),
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        CupertinoApp(
          theme: GainerTheme.light,
          builder: (context, child) => GainerDesign(child: child!),
          home: CupertinoPageScaffold(
            child: AppearanceScope(
              controller: controller,
              child: const Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: GainerSpacing.m),
                  child: AppearanceMoreSection(),
                ),
              ),
            ),
          ),
        ),
      );
    }

    /// Der Titel steht in einer Zeile, nicht mitten im Wort umgebrochen.
    void expectTitleInOneLine(WidgetTester tester) {
      final title = tester.renderObject<RenderParagraph>(
        find.text('Darstellung'),
      );
      expect(
        title.getMaxIntrinsicWidth(double.infinity),
        lessThanOrEqualTo(title.size.width + 0.5),
      );
    }

    testWidgets('rechts, wenn beides in eine Zeile passt (393 pt, 1,0)', (
      tester,
    ) async {
      await pumpInMore(tester, width: 393, scale: 1);

      final listRow = tester.widget<GainerListRow>(row());
      expect(listRow.value, 'Mint · Automatisch');
      expect(listRow.subtitle, isNull);
      expectTitleInOneLine(tester);
    });

    for (final (width, scale) in [(320.0, 1.0), (393.0, 1.2), (393.0, 1.4)]) {
      testWidgets('als Untertitel, wenn der Wert den Titel umbräche '
          '($width pt, $scale)', (tester) async {
        await pumpInMore(tester, width: width, scale: scale);

        final listRow = tester.widget<GainerListRow>(row());
        expect(listRow.value, isNull);
        expect(listRow.subtitle, 'Mint · Automatisch');
        expect(
          tester.getTopLeft(find.text('Mint · Automatisch')).dy,
          greaterThan(tester.getTopLeft(find.text('Darstellung')).dy),
        );
        expectTitleInOneLine(tester);
        expect(tester.takeException(), isNull);
      });
    }
  });

  testWidgets('eine unbekannte Welt zeigt Signal', (tester) async {
    final controller = AppearanceController.inMemory(
      const AppearanceSettings(colorWorldId: 'volt'),
    );
    addTearDown(controller.dispose);

    await pumpSection(tester, controller: controller);

    expect(tester.widget<GainerListRow>(row()).value, 'Signal · Automatisch');
  });

  testWidgets('öffnet „Darstellung“ mit dem Controller der App', (
    tester,
  ) async {
    final controller = AppearanceController.inMemory();
    addTearDown(controller.dispose);
    await pumpSection(tester, controller: controller);

    await tester.tap(row());
    await tester.pumpAndSettle();

    final screen = tester.widget<AppearanceScreen>(
      find.byType(AppearanceScreen),
    );
    expect(screen.controller, same(controller));

    await tester.tap(find.text('Hell'));
    await tester.pump();
    expect(controller.value.mode, AppearanceMode.light);
  });

  testWidgets('ohne App darüber gilt eine Wahl nur im Speicher', (
    tester,
  ) async {
    await pumpSection(tester);

    expect(tester.widget<GainerListRow>(row()).value, 'Signal · Automatisch');
    await tester.tap(row());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dunkel'));
    await tester.pump();
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();

    expect(tester.widget<GainerListRow>(row()).value, 'Signal · Dunkel');
  });

  group('in Mehr', () {
    Finder verticalList() => find
        .byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down,
        )
        .first;

    for (final scale in [1.0, 1.4, 2.0]) {
      testWidgets('„App“ steht vor „Info“, ohne Überlauf auf 320 pt bei '
          'Textgröße $scale', (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final fixture = await tester.runAsync(createUiDesignFixture);
        if (fixture == null) throw StateError('Fixture fehlt.');
        addTearDown(() => tester.runAsync(fixture.dispose));
        await tester.pumpWidget(fixture.app(GainerTheme.light));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Mehr').last);
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(row(), 120, scrollable: verticalList());
        await tester.scrollUntilVisible(
          findKennung('Info'),
          120,
          scrollable: verticalList(),
        );
        await tester.scrollUntilVisible(
          findKennung('App'),
          -120,
          scrollable: verticalList(),
        );
        final app = tester.getTopLeft(findKennung('App')).dy;
        final darstellung = tester.getTopLeft(row()).dy;
        expect(app, lessThan(darstellung));
        await tester.scrollUntilVisible(
          findKennung('Info'),
          120,
          scrollable: verticalList(),
        );
        expect(
          tester.getTopLeft(row()).dy,
          lessThan(tester.getTopLeft(findKennung('Info')).dy),
        );
        if (scale >= 1.5) {
          // Bei großer Schrift steht der Wert unter dem Titel.
          expect(
            tester.getTopLeft(find.text('Signal · Automatisch')).dy,
            greaterThan(tester.getTopLeft(find.text('Darstellung')).dy),
          );
        }
        expect(tester.takeException(), isNull);
      });
    }
  });
}
