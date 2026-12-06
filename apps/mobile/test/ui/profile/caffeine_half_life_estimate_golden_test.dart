import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/profile/caffeine_half_life_estimate_sheet.dart';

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
    testWidgets('half-life estimate ${variant.name}', (tester) async {
      tester.view.physicalSize = const Size(390, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        _app(
          variant.brightness,
          variant.scale,
          CupertinoPageScaffold(
            child: GainerSheetFrame(
              child: CaffeineHalfLifeEstimateSheet(
                current: 5,
                onSave: (_) async => null,
              ),
            ),
          ),
        ),
      );
      for (final (key, label) in const [
        ('caffeine-estimate-smoking', 'Ja'),
        ('caffeine-estimate-pill', 'Nein'),
      ]) {
        await tester.tap(
          find.descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.text(label),
          ),
        );
        await tester.pumpAndSettle();
      }

      expect(
        find.text('Geschätzte Halbwertszeit: 3,5 Stunden'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(GainerSheetFrame),
        matchesGoldenFile(
          'goldens/caffeine_half_life_estimate_${variant.name}.png',
        ),
      );
    }, tags: ['golden']);
  }
}
