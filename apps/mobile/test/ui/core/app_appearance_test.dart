import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/appearance/appearance_controller.dart';
import 'package:gainer_mobile/data/services/appearance/appearance_store.dart';
import 'package:gainer_mobile/data/services/platform/platform_ports.dart';
import 'package:gainer_mobile/domain/models/appearance/appearance_settings.dart';
import 'package:gainer_mobile/main.dart' show loadGainerApp;
import 'package:gainer_mobile/ui/core/app.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/appearance/appearance_scope.dart';

/// Erscheinungsbild in der App (Spec 8.2): wirksame Helligkeit statt der
/// Plattformhelligkeit, geladen vor dem ersten Bild, Wechsel ohne Neustart.
void main() {
  GainerColors palette(Brightness brightness) =>
      GainerColorWorlds.standard.palettes(brightness).page;

  void platformBrightness(WidgetTester tester, Brightness brightness) {
    tester.platformDispatcher.platformBrightnessTestValue = brightness;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  }

  BuildContext home(WidgetTester tester) =>
      tester.element(find.byType(StartupConfigurationErrorScreen));

  void expectBrightness(BuildContext context, Brightness brightness) {
    expect(GainerDesign.colorsOf(context), palette(brightness));
    expect(MediaQuery.platformBrightnessOf(context), brightness);
    expect(CupertinoTheme.brightnessOf(context), brightness);
  }

  testWidgets('Plattform hell, Modus dunkel: dunkle Rollen und dunkle '
      'Plattformhelligkeit', (tester) async {
    platformBrightness(tester, Brightness.light);
    final controller = AppearanceController.inMemory(
      const AppearanceSettings(mode: AppearanceMode.dark),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(GainerMobileApp(appearance: controller));

    expectBrightness(home(tester), Brightness.dark);
  });

  testWidgets('Plattform dunkel, Modus hell: helle Rollen', (tester) async {
    platformBrightness(tester, Brightness.dark);
    final controller = AppearanceController.inMemory(
      const AppearanceSettings(mode: AppearanceMode.light),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(GainerMobileApp(appearance: controller));

    expectBrightness(home(tester), Brightness.light);
  });

  testWidgets('Automatisch folgt einem Systemwechsel', (tester) async {
    platformBrightness(tester, Brightness.light);
    final controller = AppearanceController.inMemory();
    addTearDown(controller.dispose);
    await tester.pumpWidget(GainerMobileApp(appearance: controller));
    expectBrightness(home(tester), Brightness.light);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pump();

    expectBrightness(home(tester), Brightness.dark);
  });

  testWidgets('erzwungenes Hell bleibt bei einem Systemwechsel', (
    tester,
  ) async {
    platformBrightness(tester, Brightness.light);
    final controller = AppearanceController.inMemory(
      const AppearanceSettings(mode: AppearanceMode.light),
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(GainerMobileApp(appearance: controller));

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pump();

    expectBrightness(home(tester), Brightness.light);
  });

  testWidgets('Wechsel ohne Neustart: fokussiertes Feld behält Wert und '
      'Fokus, die offene Seite bleibt', (tester) async {
    platformBrightness(tester, Brightness.light);
    final controller = AppearanceController.inMemory();
    addTearDown(controller.dispose);
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final text = TextEditingController();
    addTearDown(text.dispose);
    await tester.pumpWidget(GainerMobileApp(appearance: controller));

    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(
      navigator.push(
        CupertinoPageRoute<void>(
          builder: (_) => CupertinoPageScaffold(
            child: Center(
              child: CupertinoTextField(
                key: const ValueKey('weight'),
                controller: text,
                focusNode: focus,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('weight')));
    await tester.enterText(find.byKey(const ValueKey('weight')), '82,5');
    await tester.pump();
    final editable = tester.state(find.byType(EditableText));
    expect(focus.hasFocus, isTrue);

    await controller.setMode(AppearanceMode.dark);
    await tester.pump();

    final field = tester.element(find.byKey(const ValueKey('weight')));
    expectBrightness(field, Brightness.dark);
    expect(focus.hasFocus, isTrue);
    expect(text.text, '82,5');
    expect(tester.state(find.byType(EditableText)), same(editable));
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).keyboardAppearance,
      Brightness.dark,
    );
    expect(navigator.canPop(), isTrue);
  });

  testWidgets('„Bewegung reduzieren“ von iOS gilt ab dem ersten Bild und beim '
      'Umschalten; Seite, Eingabe und Fokus bleiben', (tester) async {
    final platform = tester.platformDispatcher;
    addTearDown(platform.clearAccessibilityFeaturesTestValue);
    // iOS meldet nur `reduceMotion`, nicht `disableAnimations`.
    const reduced = FakeAccessibilityFeatures(reduceMotion: true);
    platform.accessibilityFeaturesTestValue = reduced;

    await tester.pumpWidget(const GainerMobileApp());
    expect(MediaQuery.disableAnimationsOf(home(tester)), isTrue);

    const field = ValueKey('weight');
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(
      navigator.push(
        CupertinoPageRoute<void>(
          builder: (_) => const CupertinoPageScaffold(
            child: Center(child: CupertinoTextField(key: field)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(field), '82,5');
    await tester.pump();
    final editable = tester.state<EditableTextState>(find.byType(EditableText));

    for (final (features, disabled) in const [
      (FakeAccessibilityFeatures(), false),
      (reduced, true),
    ]) {
      platform.accessibilityFeaturesTestValue = features;
      await tester.pump();

      expect(
        MediaQuery.disableAnimationsOf(tester.element(find.byKey(field))),
        disabled,
      );
      expect(tester.state(find.byType(EditableText)), same(editable));
      expect(editable.textEditingValue.text, '82,5');
      expect(editable.widget.focusNode.hasFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
    }
  });

  testWidgets('eine unbekannte Farbwelt fällt auf Signal', (tester) async {
    final controller = AppearanceController.inMemory(
      const AppearanceSettings(colorWorldId: 'neon'),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(GainerMobileApp(appearance: controller));

    expect(
      GainerDesign.worldOf(home(tester)),
      same(GainerColorWorlds.standard),
    );
  });

  testWidgets('stellt den Controller für Mehr › Darstellung bereit', (
    tester,
  ) async {
    final controller = AppearanceController.inMemory();
    addTearDown(controller.dispose);

    await tester.pumpWidget(GainerMobileApp(appearance: controller));

    expect(AppearanceScope.maybeOf(home(tester)), same(controller));
  });

  testWidgets('ohne Controller gilt eine Wahl im Speicher mit Standards', (
    tester,
  ) async {
    platformBrightness(tester, Brightness.dark);

    await tester.pumpWidget(const GainerMobileApp());

    final scoped = AppearanceScope.maybeOf(home(tester));
    expect(scoped?.value, const AppearanceSettings());
    expectBrightness(home(tester), Brightness.dark);
  });

  group('Laden vor runApp', () {
    testWidgets('das erste Bild zeigt schon die gespeicherte Wahl', (
      tester,
    ) async {
      platformBrightness(tester, Brightness.light);
      final platform = _Platform();

      final app = await loadGainerApp(
        configuration: null,
        store: InMemoryAppearanceStore(
          const AppearanceSettings(mode: AppearanceMode.dark),
        ),
        platform: platform,
      );
      addTearDown(() => app.appearance?.dispose());
      // Nur ein Bild, ohne Nachlauf: Hier dürfte nichts Helles aufblitzen.
      await tester.pumpWidget(app);

      expectBrightness(home(tester), Brightness.dark);
      expect(platform.styles, [AppearanceMode.dark]);
    });

    testWidgets('eine hängende Plattform hält den Start nicht auf', (
      tester,
    ) async {
      final app = await loadGainerApp(
        configuration: null,
        store: InMemoryAppearanceStore(
          const AppearanceSettings(mode: AppearanceMode.light),
        ),
        platform: _Platform(hang: true),
      );
      addTearDown(() => app.appearance?.dispose());

      await tester.pumpWidget(app);

      expectBrightness(home(tester), Brightness.light);
    });
  });
}

class _Platform implements AppearancePlatform {
  _Platform({this.hang = false});

  final bool hang;
  final styles = <AppearanceMode>[];

  @override
  Future<void> setInterfaceStyle(AppearanceMode mode) {
    styles.add(mode);
    return hang ? Completer<void>().future : Future.value();
  }
}
