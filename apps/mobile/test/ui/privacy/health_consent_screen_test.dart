import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/features/privacy/health_consent_gate.dart';
import 'package:gainer_mobile/ui/features/privacy/health_consent_screen.dart';

import '../../support/fake_ai_consent.dart' show networkFailure;
import '../../support/fake_health_consent.dart';
import '../cardio/cardio_test_support.dart';
import '../training/training_test_support.dart';

void main() {
  const grantKey = ValueKey('health-consent-grant');
  const declineKey = ValueKey('health-consent-decline');

  GainerPillButton button(WidgetTester tester, Key key) =>
      tester.widget<GainerPillButton>(find.byKey(key));

  Future<void> pumpScreen(
    WidgetTester tester,
    FakeHealthConsent fake, {
    double textScale = 1,
    Future<void> Function()? decline,
  }) async {
    phoneSize(tester);
    await tester.pumpWidget(
      trainingTestApp(
        textScale: textScale,
        home: HealthConsentScreen(
          consent: fake.repository,
          decline: decline ?? () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapButton(WidgetTester tester, Key key) async {
    await scrollIntoView(tester, find.byKey(key));
    await tester.tap(find.byKey(key));
  }

  testWidgets('names data, purpose, storage, revocation and adults only', (
    tester,
  ) async {
    final fake = fakeHealthConsent(granted: false);
    await pumpScreen(tester, fake);

    expect(find.text(healthConsentTitle), findsWidgets);
    for (final text in [
      healthConsentCategories,
      healthConsentPurpose,
      healthConsentStorage,
      healthConsentRevocation,
      healthConsentAdultsOnly,
    ]) {
      await scrollIntoView(tester, find.text(text));
      expect(find.text(text), findsOneWidget);
    }
    expect(healthConsentCategories, contains('Gewicht'));
    expect(healthConsentCategories, contains('Körperfett'));
    expect(healthConsentCategories, contains('Schlaf'));
    expect(healthConsentCategories, contains('Ruhepuls'));
    expect(healthConsentCategories, contains('HRV'));
    expect(healthConsentCategories, contains('Herzfrequenz'));
    expect(healthConsentCategories, contains('Ernährung'));
    expect(healthConsentCategories, contains('Training'));
    expect(healthConsentRevocation, contains('Mehr → Datenschutz'));
    // Nichts ist vorausgewählt: kein Schalter, nichts gesendet.
    expect(find.byType(GainerSwitch), findsNothing);
    expect(find.byType(CupertinoCheckbox), findsNothing);
    expect(fake.service.grants, isEmpty);
  });

  testWidgets('section headers are VoiceOver headers', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpScreen(tester, fakeHealthConsent(granted: false));

    expect(
      tester.getSemantics(find.text(healthConsentCategoriesHeader)),
      isSemantics(isHeader: true, label: healthConsentCategoriesHeader),
    );
    await scrollIntoView(tester, find.byKey(grantKey));
    expect(
      tester.getSemantics(find.byKey(grantKey)),
      isSemantics(
        isButton: true,
        hasTapAction: true,
        label: healthConsentGrantLabel,
      ),
    );
    handle.dispose();
  });

  testWidgets('the privacy policy link opens the policy', (tester) async {
    final fake = fakeHealthConsent(granted: false);
    await pumpScreen(tester, fake);

    const link = ValueKey('health-consent-policy-link');
    await scrollIntoView(tester, find.byKey(link));
    await tester.tap(find.byKey(link));
    await tester.pumpAndSettle();

    expect(fake.opened, [1]);
  });

  testWidgets('„Einwilligen“ shows progress and grants', (tester) async {
    final fake = fakeHealthConsent(granted: false);
    fake.service.grantGate = Completer<void>();
    await pumpScreen(tester, fake);

    await tapButton(tester, grantKey);
    await tester.pump();
    expect(button(tester, grantKey).isLoading, isTrue);
    expect(button(tester, declineKey).onPressed, isNull);

    fake.service.grantGate!.complete();
    await tester.pumpAndSettle();
    expect(fake.service.grants, [1]);
    expect(fake.repository.granted.value, isTrue);
    expect(fake.grantedCallbacks, [1]);
  });

  testWidgets('a failure offers „Erneut versuchen“', (tester) async {
    final fake = fakeHealthConsent(granted: false);
    fake.service.grantFailure = const ApiException(
      statusCode: 500,
      code: 'http_500',
      message: 'x',
    );
    await pumpScreen(tester, fake);

    await tapButton(tester, grantKey);
    await tester.pumpAndSettle();
    expect(find.text(healthConsentSaveFailed), findsOneWidget);
    expect(button(tester, grantKey).label, healthConsentRetryLabel);

    fake.service.grantFailure = null;
    await tapButton(tester, grantKey);
    await tester.pumpAndSettle();
    expect(fake.repository.granted.value, isTrue);
    expect(find.text(healthConsentSaveFailed), findsNothing);
  });

  testWidgets('a network failure asks for a connection', (tester) async {
    final fake = fakeHealthConsent(granted: false);
    fake.service.grantFailure = networkFailure;
    await pumpScreen(tester, fake);

    await tapButton(tester, grantKey);
    await tester.pumpAndSettle();
    expect(find.text(healthConsentOnlineRequired), findsOneWidget);
  });

  testWidgets('offline „Einwilligen“ is disabled and explained', (
    tester,
  ) async {
    final fake = fakeHealthConsent(granted: false, online: false);
    await pumpScreen(tester, fake);

    await scrollIntoView(tester, find.byKey(grantKey));
    expect(
      find.byKey(const ValueKey('health-consent-offline')),
      findsOneWidget,
    );
    expect(button(tester, grantKey).onPressed, isNull);
    expect(button(tester, declineKey).onPressed, isNotNull);
  });

  testWidgets('„Ablehnen“ signs out through the decline path', (tester) async {
    final fake = fakeHealthConsent(granted: false);
    var declined = 0;
    await pumpScreen(tester, fake, decline: () async => declined++);

    await tapButton(tester, declineKey);
    await tester.pumpAndSettle();
    expect(declined, 1);
    expect(fake.service.grants, isEmpty);
  });

  for (final scale in [1.3, 2.0]) {
    testWidgets('does not overflow at text size $scale', (tester) async {
      await pumpScreen(
        tester,
        fakeHealthConsent(granted: false),
        textScale: scale,
      );

      for (final key in [grantKey, declineKey]) {
        await scrollIntoView(tester, find.byKey(key));
        expect(find.byKey(key), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }

  group('HealthConsentGate', () {
    Future<List<int>> pumpGate(
      WidgetTester tester,
      FakeHealthConsent fake,
    ) async {
      final required = <int>[];
      phoneSize(tester);
      await tester.pumpWidget(
        trainingTestApp(
          home: HealthConsentGate(
            consent: fake.repository,
            decline: () async {},
            onRequired: () async => required.add(1),
            child: const CupertinoPageScaffold(child: Text('Shell')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return required;
    }

    testWidgets('an unknown state does not block', (tester) async {
      final fake = fakeHealthConsent(granted: false);
      await pumpGate(tester, fake);

      expect(fake.repository.granted.value, isNull);
      expect(find.text('Shell'), findsOneWidget);
      expect(find.byType(HealthConsentScreen), findsNothing);
    });

    testWidgets('missing consent replaces the shell until granted', (
      tester,
    ) async {
      final fake = fakeHealthConsent(granted: false);
      final required = await pumpGate(tester, fake);

      await fake.repository.refresh();
      await tester.pumpAndSettle();
      expect(find.byType(HealthConsentScreen), findsOneWidget);
      expect(find.text('Shell'), findsNothing);
      expect(required, [1]);

      await tapButton(tester, grantKey);
      await tester.pumpAndSettle();
      expect(find.text('Shell'), findsOneWidget);
      expect(find.byType(HealthConsentScreen), findsNothing);
    });

    testWidgets('health_consent_required from any request shows the screen', (
      tester,
    ) async {
      final fake = fakeHealthConsent();
      await fake.repository.refresh();
      await pumpGate(tester, fake);
      expect(find.text('Shell'), findsOneWidget);

      fake.repository.markRequired();
      await tester.pumpAndSettle();
      expect(find.byType(HealthConsentScreen), findsOneWidget);
    });
  });
}
