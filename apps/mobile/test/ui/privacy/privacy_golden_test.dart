import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/privacy/ai_consent_prompt.dart';
import 'package:gainer_mobile/ui/features/privacy/health_consent_screen.dart';
import 'package:gainer_mobile/ui/features/privacy/privacy_screen.dart';

import '../../support/fake_ai_consent.dart';
import '../../support/fake_health_consent.dart';
import '../cardio/cardio_test_support.dart';
import '../training/training_test_support.dart';

void main() {
  testWidgets('privacy screen matches golden (light)', (tester) async {
    phoneSize(tester);
    final fake = fakeAiConsent(granted: true);
    await tester.pumpWidget(
      trainingTestApp(
        home: PrivacyScreen(
          consent: fake.repository,
          healthConsent: fakeHealthConsent().repository,
          revokeHealthConsent: () async {},
          requestAccountDeletion: () async {},
          openPrivacyPolicy: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(PrivacyScreen),
      matchesGoldenFile('goldens/privacy_screen_light.png'),
    );
  }, tags: ['golden']);

  testWidgets('health consent screen matches golden (light)', (tester) async {
    phoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        home: HealthConsentScreen(
          consent: fakeHealthConsent(granted: false).repository,
          decline: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(HealthConsentScreen),
      matchesGoldenFile('goldens/health_consent_screen_light.png'),
    );
  }, tags: ['golden']);

  testWidgets('AI consent dialog matches golden (light)', (tester) async {
    await _openAiConsentDialog(tester);

    await expectLater(
      find.byType(CupertinoApp),
      matchesGoldenFile('goldens/ai_consent_dialog_light.png'),
    );
  }, tags: ['golden']);

  // Überlauf bei großer Schrift prüft ein Widget-Test ohne Bild.
  testWidgets('AI consent dialog fits at text size 2', (tester) async {
    await _openAiConsentDialog(tester, textScale: 2);

    expect(tester.takeException(), isNull);
  });
}

Future<void> _openAiConsentDialog(
  WidgetTester tester, {
  double textScale = 1,
}) async {
  phoneSize(tester);
  final fake = fakeAiConsent();
  await tester.pumpWidget(
    trainingTestApp(
      textScale: textScale,
      home: Builder(
        builder: (context) => CupertinoPageScaffold(
          child: Center(
            child: CupertinoButton(
              onPressed: () => ensureAiConsent(context, fake.repository),
              child: const Text('KI'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('KI'));
  await tester.pumpAndSettle();
}
