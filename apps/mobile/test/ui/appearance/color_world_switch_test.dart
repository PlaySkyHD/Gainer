import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/appearance/appearance_controller.dart';
import 'package:gainer_mobile/data/services/appearance/appearance_store.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/appearance/appearance_settings.dart';
import 'package:gainer_mobile/main.dart' show loadGainerApp;
import 'package:gainer_mobile/ui/core/app.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/appearance/appearance_screen.dart';

/// Farbwelt in der ganzen App (Spec 8.1, 8.3): Ein Tipp auf der Seite
/// „Darstellung“ wirkt sofort und ohne Neustart; die gespeicherte Welt gilt
/// schon im ersten Bild.
void main() {
  // Auch unter der geöffneten Seite „Darstellung“.
  BuildContext home(WidgetTester tester) => tester.element(
    find.byType(StartupConfigurationErrorScreen, skipOffstage: false),
  );

  Finder panel(String id) => find.byKey(ValueKey('color-world-$id'));

  Finder verticalList() => find
      .byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      )
      .last;

  testWidgets(
    'ein Tipp auf „Mitternacht“ färbt die App sofort, die Seite bleibt '
    'offen',
    (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final controller = AppearanceController.inMemory();
      addTearDown(controller.dispose);
      await tester.pumpWidget(GainerMobileApp(appearance: controller));
      expect(
        GainerDesign.worldOf(home(tester)),
        same(GainerColorWorlds.signal),
      );

      Navigator.of(home(tester)).push(
        CupertinoPageRoute<void>(
          builder: (_) => AppearanceScreen(controller: controller),
        ),
      );
      await tester.pumpAndSettle();
      final screenState = tester.element(find.byType(AppearanceScreen));
      await tester.scrollUntilVisible(
        panel('iris'),
        80,
        scrollable: verticalList(),
      );

      await tester.tap(panel('mitternacht'));
      await tester.pump();

      final screen = tester.element(find.byType(AppearanceScreen));
      // Dieselbe Seite, kein Neuaufbau der Route.
      expect(screen, same(screenState));
      final midnightDark = GainerColorWorlds.mitternacht.palettes(
        Brightness.dark,
      );
      expect(GainerDesign.worldOf(screen), same(GainerColorWorlds.mitternacht));
      expect(GainerDesign.colorsOf(screen), same(midnightDark.page));
      expect(
        GainerDesign.colorsOf(home(tester)).signal,
        const Color(0xFF3DF2A0),
      );

      await tester.tap(panel('iris'));
      await tester.pump();
      expect(
        GainerDesign.colorsOf(tester.element(find.byType(AppearanceScreen))),
        same(GainerColorWorlds.iris.palettes(Brightness.dark).page),
      );
      expect(controller.value.colorWorldId, 'iris');
    },
  );

  testWidgets('die gespeicherte Welt gilt schon im ersten Bild', (
    tester,
  ) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    final app = await loadGainerApp(
      configuration: null,
      store: InMemoryAppearanceStore(
        const AppearanceSettings(colorWorldId: 'iris'),
      ),
      platform: _Platform(),
    );
    addTearDown(() => app.appearance?.dispose());
    // Nur ein Bild, ohne Nachlauf: Hier dürfte kein Gelb aufblitzen.
    await tester.pumpWidget(app);

    expect(GainerDesign.worldOf(home(tester)), same(GainerColorWorlds.iris));
    expect(
      GainerDesign.colorsOf(home(tester)),
      same(GainerColorWorlds.iris.palettes(Brightness.light).page),
    );
  });
}

class _Platform implements AppearancePlatform {
  @override
  Future<void> setInterfaceStyle(AppearanceMode mode) => Future.value();
}
