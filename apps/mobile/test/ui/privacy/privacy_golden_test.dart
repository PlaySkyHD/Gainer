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
  const variants = [
    (name: 'light', brightness: Brightness.light, scale: 1.0),
    (name: 'dark', brightness: Brightness.dark, scale: 1.0),
    (name: 'light_text2', brightness: Brightness.light, scale: 2.0),
  ];

  for (final variant in variants) {
    testWidgets('privacy screen matches golden (${variant.name})', (
      tester,
    ) async {
      phoneSize(tester);
      final fake = fakeAiConsent(granted: true);
      await tester.pumpWidget(
        trainingTestApp(
          brightness: variant.brightness,
          textScale: variant.scale,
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
        matchesGoldenFile('goldens/privacy_screen_${variant.name}.png'),
      );
    }, tags: ['golden']);

    testWidgets('health consent screen matches golden (${variant.name})', (
      tester,
    ) async {
      phoneSize(tester);
      await tester.pumpWidget(
        trainingTestApp(
          brightness: variant.brightness,
          textScale: variant.scale,
          home: HealthConsentScreen(
            consent: fakeHealthConsent(granted: false).repository,
            decline: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(HealthConsentScreen),
        matchesGoldenFile('goldens/health_consent_screen_${variant.name}.png'),
      );
    }, tags: ['golden']);

    testWidgets('AI consent dialog matches golden (${variant.name})', (
      tester,
    ) async {
      phoneSize(tester);
      final fake = fakeAiConsent();
      await tester.pumpWidget(
        trainingTestApp(
          brightness: variant.brightness,
          textScale: variant.scale,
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

      await expectLater(
        find.byType(CupertinoApp),
        matchesGoldenFile('goldens/ai_consent_dialog_${variant.name}.png'),
      );
    }, tags: ['golden']);
  }
}
