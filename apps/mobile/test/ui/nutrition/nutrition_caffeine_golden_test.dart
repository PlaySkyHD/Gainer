import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/domain/models/nutrition/caffeine_curve.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/nutrition/caffeine_sheet.dart';

/// Kaffee am Morgen, Espresso am Nachmittag und Restkoffein vom Vorabend:
/// über 400 mg und zur Schlafenszeit über der Toleranz, damit der Über-Satz
/// mit Symbol und der 400-mg-Hinweis im Bild stehen; der Bereich zur
/// Schlafwirkung ist eingeklappt.
CaffeineCurve _curve() => CaffeineCurve(
  day: const [
    (minute: 480, milligrams: 180),
    (minute: 780, milligrams: 133),
    (minute: 960, milligrams: 100),
  ],
  previousDay: const [(minute: 1260, milligrams: 90)],
  settings: const CaffeineSettings(),
);

/// Ein Kaffee am Morgen: zur Schlafenszeit unter der Toleranz, damit der
/// Unter-Satz ohne Symbol im Bild steht.
CaffeineCurve _underCurve() => CaffeineCurve(
  day: const [(minute: 480, milligrams: 100)],
  previousDay: const [],
  settings: const CaffeineSettings(),
);

Widget _app(Brightness brightness, double scale, Widget home) => CupertinoApp(
  debugShowCheckedModeBanner: false,
  theme: GainerTheme.forBrightness(brightness),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      platformBrightness: brightness,
      textScaler: TextScaler.linear(scale),
    ),
    child: GainerDesign(child: child!),
  ),
  home: home,
);

void main() {
  for (final variant in const [
    (name: 'light', brightness: Brightness.light, scale: 1.0),
    (name: 'dark', brightness: Brightness.dark, scale: 1.0),
    (name: 'light_scale2', brightness: Brightness.light, scale: 2.0),
    (name: 'dark_scale2', brightness: Brightness.dark, scale: 2.0),
  ]) {
    testWidgets('caffeine row ${variant.name}', (tester) async {
      tester.view.physicalSize = const Size(390, 240);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        _app(
          variant.brightness,
          variant.scale,
          CupertinoPageScaffold(
            child: Padding(
              padding: const EdgeInsets.all(GainerSpacing.m),
              child: Align(
                alignment: Alignment.topCenter,
                child: NutritionCaffeineRow(curve: _curve(), onTap: () {}),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(CupertinoPageScaffold),
        matchesGoldenFile('goldens/nutrition_caffeine_row_${variant.name}.png'),
      );
    }, tags: ['golden']);

    testWidgets('caffeine sheet ${variant.name}', (tester) async {
      tester.view.physicalSize = const Size(390, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        _app(
          variant.brightness,
          variant.scale,
          CupertinoPageScaffold(
            child: GainerSheetFrame(
              child: CaffeineSheet(curve: _curve(), onOpenSettings: () {}),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(GainerSheetFrame),
        matchesGoldenFile(
          'goldens/nutrition_caffeine_sheet_${variant.name}.png',
        ),
      );
    }, tags: ['golden']);

    testWidgets('caffeine sheet sleep info open ${variant.name}', (
      tester,
    ) async {
      tester.view.physicalSize = Size(390, variant.scale > 1 ? 3000 : 1700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        _app(
          variant.brightness,
          variant.scale,
          CupertinoPageScaffold(
            child: GainerSheetFrame(
              child: CaffeineSheet(curve: _underCurve(), onOpenSettings: () {}),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('caffeine-sleep-info')));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey('caffeine-sleep-info-body')),
        findsOneWidget,
      );
      await expectLater(
        find.byType(GainerSheetFrame),
        matchesGoldenFile(
          'goldens/nutrition_caffeine_sheet_sleep_info_${variant.name}.png',
        ),
      );
    }, tags: ['golden']);
  }
}
