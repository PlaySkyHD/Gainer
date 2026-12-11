import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/theme.dart';
import 'package:gainer_mobile/ui/features/nutrition/nutrition_averages_view.dart';

import 'nutrition_averages_test.dart' show seededRepository, today;

void main() {
  testWidgets('nutrition averages light', (tester) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = await seededRepository();
    final overview = await repository.readAverages(today);
    await tester.pumpWidget(
      CupertinoApp(
        debugShowCheckedModeBanner: false,
        theme: GainerTheme.forBrightness(Brightness.light),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(platformBrightness: Brightness.light),
          child: GainerDesign(child: child!),
        ),
        home: CupertinoPageScaffold(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: GainerSheetFrame(
              child: NutritionAveragesSheet(overview: overview, initialDays: 7),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(CupertinoPageScaffold),
      matchesGoldenFile('goldens/nutrition_averages_light.png'),
    );
  }, tags: ['golden']);
}
