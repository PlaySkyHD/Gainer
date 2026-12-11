import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/features/strava/strava_screen.dart';

import '../cardio/cardio_test_support.dart';
import '../training/training_test_support.dart';
import 'strava_test_support.dart';

void main() {
  testWidgets('strava screen matches golden in light mode', (tester) async {
    phoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        home: StravaScreen(
          service: FakeStravaService(stravaStatus()),
          online: true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(StravaScreen),
      matchesGoldenFile('goldens/strava_screen_light.png'),
    );
  }, tags: ['golden']);
}
