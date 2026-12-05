import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/privacy/ai_consent_prompt.dart';
import 'package:gainer_mobile/ui/features/privacy/privacy_screen.dart';

import '../../support/fake_ai_consent.dart';
import '../../support/fake_health_consent.dart';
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
    FakeHealthConsent? health,
    Future<void> Function()? revokeHealthConsent,
    Future<void> Function()? requestAccountDeletion,
  }) async {
    phoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        textScale: textScale,
        home: PrivacyScreen(
          consent: fake.repository,
          healthConsent: (health ?? fakeHealthConsent()).repository,
          revokeHealthConsent: revokeHealthConsent ?? () async {},
          requestAccountDeletion: requestAccountDeletion ?? () async {},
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

  group('Gesundheitsdaten', () {
    const revokeRow = ValueKey('privacy-health-consent-revoke');

    Future<void> openRevocation(WidgetTester tester) async {
      await scrollIntoView(tester, find.byKey(revokeRow));
      await tester.tap(find.byKey(revokeRow));
      await tester.pumpAndSettle();
    }

    testWidgets('shows the date of the consent below the AI consent', (
      tester,
    ) async {
      await pumpScreen(tester, fakeAiConsent());
      await tester.pumpAndSettle();

      await scrollIntoView(
        tester,
        find.byKey(const ValueKey('privacy-health-consent-revoke')),
      );
      expect(find.text(healthConsentSectionHeader), findsOneWidget);
      expect(find.text('Eingewilligt am 4. Dez. 2026'), findsOneWidget);
      expect(find.text(healthConsentRevokeLabel), findsOneWidget);
      expect(
        tester.getTopLeft(find.text(healthConsentSectionHeader)).dy,
        greaterThan(tester.getTopLeft(find.text(aiConsentSwitchLabel)).dy),
      );
    });

    testWidgets('revoking asks first and cancelling changes nothing', (
      tester,
    ) async {
      var revoked = 0;
      await pumpScreen(
        tester,
        fakeAiConsent(),
        revokeHealthConsent: () async => revoked++,
      );
      await tester.pumpAndSettle();

      await openRevocation(tester);
      expect(find.text(healthConsentRevokeTitle), findsOneWidget);
      expect(find.text(healthConsentRevokeMessage), findsOneWidget);

      await tester.tap(find.text('Abbrechen'));
      await tester.pumpAndSettle();
      expect(revoked, 0);

      await openRevocation(tester);
      await tester.tap(find.text(healthConsentRevokeConfirm));
      await tester.pumpAndSettle();
      expect(revoked, 1);
    });

    testWidgets('the only admin stays signed in and sees a hint', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        fakeAiConsent(),
        revokeHealthConsent: () async => throw const ApiException(
          statusCode: 409,
          code: 'last_account_operator',
          message: 'x',
        ),
      );
      await tester.pumpAndSettle();

      await openRevocation(tester);
      await tester.tap(find.text(healthConsentRevokeConfirm));
      await tester.pumpAndSettle();

      expect(find.text(healthConsentLastOperator), findsOneWidget);
    });

    testWidgets('a network failure asks for a connection', (tester) async {
      await pumpScreen(
        tester,
        fakeAiConsent(),
        revokeHealthConsent: () async => throw networkFailure,
      );
      await tester.pumpAndSettle();

      await openRevocation(tester);
      await tester.tap(find.text(healthConsentRevokeConfirm));
      await tester.pumpAndSettle();

      expect(find.text(healthConsentRevokeOnlineRequired), findsOneWidget);
    });

    testWidgets('offline the revocation is disabled', (tester) async {
      var revoked = 0;
      await pumpScreen(
        tester,
        fakeAiConsent(),
        health: fakeHealthConsent(online: false),
        revokeHealthConsent: () async => revoked++,
      );
      await tester.pumpAndSettle();

      await scrollIntoView(tester, find.byKey(revokeRow));
      final row = tester.widget<GainerListRow>(find.byKey(revokeRow));
      expect(row.enabled, isFalse);
      expect(row.subtitle, 'Online erforderlich');
      await tester.tap(find.byKey(revokeRow), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text(healthConsentRevokeTitle), findsNothing);
      expect(revoked, 0);
    });

    for (final scale in [1.3, 2.0]) {
      testWidgets('stays readable at text size $scale', (tester) async {
        await pumpScreen(tester, fakeAiConsent(), textScale: scale);
        await tester.pumpAndSettle();

        await scrollIntoView(tester, find.byKey(revokeRow));
        expect(find.text(healthConsentRevokeLabel), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('Konto löschen', () {
    const deletionRow = ValueKey('privacy-account-deletion');

    Future<void> confirmDeletion(WidgetTester tester) async {
      await scrollIntoView(tester, find.byKey(deletionRow));
      await tester.tap(find.byKey(deletionRow));
      await tester.pumpAndSettle();
      expect(find.text(accountDeletionTitle), findsOneWidget);
      expect(find.text(accountDeletionMessage), findsOneWidget);
      await tester.tap(find.text(accountDeletionConfirm));
      await tester.pumpAndSettle();
    }

    testWidgets('asks in red first; cancelling changes nothing', (
      tester,
    ) async {
      var requested = 0;
      await pumpScreen(
        tester,
        fakeAiConsent(),
        requestAccountDeletion: () async => requested++,
      );
      await tester.pumpAndSettle();

      await scrollIntoView(tester, find.byKey(deletionRow));
      expect(
        tester.widget<GainerListRow>(find.byKey(deletionRow)).isDestructive,
        isTrue,
      );
      await tester.tap(find.byKey(deletionRow));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Abbrechen'));
      await tester.pumpAndSettle();
      expect(requested, 0);

      await confirmDeletion(tester);
      expect(requested, 1);
    });

    testWidgets('a failure offers „Erneut versuchen“', (tester) async {
      var attempts = 0;
      await pumpScreen(
        tester,
        fakeAiConsent(),
        requestAccountDeletion: () async {
          attempts++;
          if (attempts == 1) {
            throw const ApiException(
              statusCode: 500,
              code: 'http_500',
              message: 'x',
            );
          }
        },
      );
      await tester.pumpAndSettle();

      await confirmDeletion(tester);
      expect(find.text(accountDeletionFailed), findsOneWidget);

      const retry = ValueKey('privacy-account-deletion-retry');
      await scrollIntoView(tester, find.byKey(retry));
      await tester.tap(find.byKey(retry));
      await tester.pumpAndSettle();
      expect(attempts, 2);
      expect(find.text(accountDeletionFailed), findsNothing);
    });

    testWidgets('the only admin sees the hint and stays', (tester) async {
      await pumpScreen(
        tester,
        fakeAiConsent(),
        requestAccountDeletion: () async => throw const ApiException(
          statusCode: 409,
          code: 'last_account_operator',
          message: 'x',
        ),
      );
      await tester.pumpAndSettle();

      await confirmDeletion(tester);
      expect(find.text(healthConsentLastOperator), findsOneWidget);
      expect(
        find.byKey(const ValueKey('privacy-account-deletion-retry')),
        findsNothing,
      );
    });

    testWidgets('a network failure asks for a connection', (tester) async {
      await pumpScreen(
        tester,
        fakeAiConsent(),
        requestAccountDeletion: () async => throw networkFailure,
      );
      await tester.pumpAndSettle();

      await confirmDeletion(tester);
      expect(find.text(accountDeletionOnlineRequired), findsOneWidget);
    });

    testWidgets('offline the action is disabled', (tester) async {
      await pumpScreen(
        tester,
        fakeAiConsent(),
        health: fakeHealthConsent(online: false),
      );
      await tester.pumpAndSettle();

      await scrollIntoView(tester, find.byKey(deletionRow));
      final row = tester.widget<GainerListRow>(find.byKey(deletionRow));
      expect(row.enabled, isFalse);
      expect(row.subtitle, 'Online erforderlich');
    });

    testWidgets('stays readable at text size 2', (tester) async {
      await pumpScreen(tester, fakeAiConsent(), textScale: 2);
      await tester.pumpAndSettle();

      await scrollIntoView(tester, find.byKey(deletionRow));
      expect(find.text(accountDeletionLabel), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
