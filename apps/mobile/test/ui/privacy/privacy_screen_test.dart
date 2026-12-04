import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/privacy/ai_consent_prompt.dart';
import 'package:gainer_mobile/ui/features/privacy/privacy_screen.dart';

import '../../support/fake_ai_consent.dart';
import '../cardio/cardio_test_support.dart';
import '../training/training_test_support.dart';

void main() {
  const switchKey = ValueKey('privacy-ai-consent-switch');

  GainerSwitch consentSwitch(WidgetTester tester) =>
      tester.widget<GainerSwitch>(find.byKey(switchKey));

  Future<void> pumpScreen(
    WidgetTester tester,
    FakeAiConsent fake, {
    double textScale = 1,
    List<int>? policyOpened,
  }) async {
    phoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        textScale: textScale,
        home: PrivacyScreen(
          consent: fake.repository,
          openPrivacyPolicy: () async => policyOpened?.add(1),
        ),
      ),
    );
  }

  testWidgets('shows the server state after loading', (tester) async {
    final fake = fakeAiConsent(granted: true);
    await pumpScreen(tester, fake);
    // Beim Laden steht ein Aktivitätsindikator statt des Schalters.
    expect(
      find.byKey(const ValueKey('privacy-ai-consent-loading')),
      findsOneWidget,
    );
    expect(find.byKey(switchKey), findsNothing);

    await tester.pumpAndSettle();
    expect(find.text(aiConsentSwitchLabel), findsOneWidget);
    expect(find.text(aiConsentFooter), findsOneWidget);
    expect(consentSwitch(tester).value, isTrue);
    expect(consentSwitch(tester).onChanged, isNotNull);
  });

  testWidgets('„Datenschutzerklärung“ opens the policy', (tester) async {
    final fake = fakeAiConsent();
    final opened = <int>[];
    await pumpScreen(tester, fake, policyOpened: opened);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('privacy-policy-link')));
    await tester.pumpAndSettle();
    expect(opened, hasLength(1));
  });

  testWidgets('switching off revokes without asking', (tester) async {
    final fake = fakeAiConsent(granted: true);
    await pumpScreen(tester, fake);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(switchKey));
    await tester.pumpAndSettle();

    expect(find.text(aiConsentTitle), findsNothing);
    expect(fake.service.revokeCalls, 1);
    expect(consentSwitch(tester).value, isFalse);
    expect(fake.repository.isGranted, isFalse);
  });

  testWidgets('a failed revocation resets the switch and explains it', (
    tester,
  ) async {
    final fake = fakeAiConsent(granted: true);
    fake.service.revokeFailure = networkFailure;
    await pumpScreen(tester, fake);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(switchKey));
    await tester.pumpAndSettle();

    expect(consentSwitch(tester).value, isTrue);
    expect(find.text(aiConsentRevokeFailed), findsOneWidget);
  });

  testWidgets('switching on shows the consent dialog', (tester) async {
    final fake = fakeAiConsent();
    await pumpScreen(tester, fake);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(switchKey));
    await tester.pumpAndSettle();
    expect(find.text(aiConsentTitle), findsOneWidget);

    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();
    expect(consentSwitch(tester).value, isFalse);
    expect(fake.service.grants, isEmpty);

    await tester.tap(find.byKey(switchKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Zustimmen'));
    await tester.pumpAndSettle();
    expect(consentSwitch(tester).value, isTrue);
    expect(fake.service.grants, [1]);
  });

  testWidgets('offline the switch is disabled and needs a connection', (
    tester,
  ) async {
    final fake = fakeAiConsent(online: false);
    await pumpScreen(tester, fake);
    await tester.pumpAndSettle();

    expect(consentSwitch(tester).onChanged, isNull);
    expect(find.text('Online erforderlich'), findsOneWidget);
    expect(fake.service.statusCalls, 0);
  });

  testWidgets('a load error disables the switch', (tester) async {
    final fake = fakeAiConsent();
    fake.service.statusFailure = networkFailure;
    await pumpScreen(tester, fake);
    await tester.pumpAndSettle();

    expect(consentSwitch(tester).onChanged, isNull);
    expect(find.text('Online erforderlich'), findsOneWidget);
  });

  for (final scale in [1.3, 2.0]) {
    testWidgets('footer stays fully readable at text size $scale', (
      tester,
    ) async {
      final fake = fakeAiConsent(granted: true);
      await pumpScreen(tester, fake, textScale: scale);
      await tester.pumpAndSettle();

      final footer = find.text(aiConsentFooter);
      await scrollIntoView(tester, footer);
      expect(footer, findsOneWidget);
      final text = tester.widget<Text>(footer);
      expect(text.maxLines, isNull);
      expect(text.overflow, isNot(TextOverflow.ellipsis));
      expect(tester.takeException(), isNull);
    });
  }
}
