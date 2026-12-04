import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/privacy/ai_consent_repository.dart';
import 'package:gainer_mobile/ui/core/components/components.dart';
import 'package:gainer_mobile/ui/core/privacy/ai_consent_prompt.dart';

import '../../support/fake_ai_consent.dart';

void main() {
  Future<List<bool>> pumpGate(
    WidgetTester tester,
    AiConsentRepository? consent,
  ) async {
    final results = <bool>[];
    await tester.pumpWidget(
      CupertinoApp(
        home: Builder(
          builder: (context) => CupertinoButton(
            onPressed: () async =>
                results.add(await ensureAiConsent(context, consent)),
            child: const Text('KI'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('KI'));
    await tester.pumpAndSettle();
    return results;
  }

  testWidgets('without consent the dialog names OpenAI and the revocation', (
    tester,
  ) async {
    final fake = fakeAiConsent();
    await pumpGate(tester, fake.repository);

    expect(find.text(aiConsentTitle), findsOneWidget);
    expect(find.textContaining('an OpenAI'), findsOneWidget);
    expect(find.textContaining('bis zu 30 Tage'), findsOneWidget);
    expect(
      find.textContaining('Mehr → Datenschutz widerrufen'),
      findsOneWidget,
    );
    // Reihenfolge: Zustimmen, Datenschutzerklärung, Abbrechen.
    final labels = tester
        .widgetList<GainerPillButton>(find.byType(GainerPillButton))
        .map((button) => button.label)
        .toList();
    expect(labels, ['Zustimmen', 'Datenschutzerklärung', 'Abbrechen']);
  });

  testWidgets('„Zustimmen“ saves the consent and continues', (tester) async {
    final fake = fakeAiConsent();
    final results = await pumpGate(tester, fake.repository);

    await tester.tap(find.text('Zustimmen'));
    await tester.pumpAndSettle();

    expect(results, [true]);
    expect(fake.service.grants, [1]);
    expect(fake.repository.isGranted, isTrue);

    // Danach kein Dialog mehr und keine weitere Anfrage.
    await tester.tap(find.text('KI'));
    await tester.pumpAndSettle();
    expect(find.text(aiConsentTitle), findsNothing);
    expect(results, [true, true]);
    expect(fake.service.statusCalls, 1);
  });

  testWidgets('„Abbrechen“ sends and saves nothing', (tester) async {
    final fake = fakeAiConsent();
    final results = await pumpGate(tester, fake.repository);

    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();

    expect(results, [false]);
    expect(fake.service.grants, isEmpty);
    expect(fake.repository.isGranted, isFalse);
  });

  testWidgets('„Datenschutzerklärung“ opens the policy and asks again', (
    tester,
  ) async {
    final fake = fakeAiConsent();
    final results = await pumpGate(tester, fake.repository);

    await tester.tap(find.text('Datenschutzerklärung'));
    await tester.pumpAndSettle();

    expect(fake.opened, hasLength(1));
    expect(find.text(aiConsentTitle), findsOneWidget);
    expect(results, isEmpty);
    await tester.tap(find.text('Zustimmen'));
    await tester.pumpAndSettle();
    expect(results, [true]);
  });

  testWidgets('a failed grant shows a hint and does not start the action', (
    tester,
  ) async {
    final fake = fakeAiConsent();
    fake.service.grantFailure = networkFailure;
    final results = await pumpGate(tester, fake.repository);

    await tester.tap(find.text('Zustimmen'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(results, [false]);
    expect(find.text(aiConsentSaveFailed), findsOneWidget);
    await tester.pumpAndSettle(gainerConfirmationDuration * 2);
  });

  testWidgets('known consent from another device shows no dialog', (
    tester,
  ) async {
    final fake = fakeAiConsent(granted: true);
    final results = await pumpGate(tester, fake.repository);

    expect(find.text(aiConsentTitle), findsNothing);
    expect(results, [true]);
  });

  testWidgets('a failed status load needs a connection', (tester) async {
    final fake = fakeAiConsent();
    fake.service.statusFailure = networkFailure;
    final results = await pumpGate(tester, fake.repository);

    expect(results, [false]);
    expect(find.text(aiConsentTitle), findsNothing);
    await tester.pumpAndSettle(gainerConfirmationDuration * 2);
  });

  testWidgets('a double tap while asking starts nothing twice', (tester) async {
    final fake = fakeAiConsent();
    fake.service.statusGate = Completer<void>();
    final results = <bool>[];
    await tester.pumpWidget(
      CupertinoApp(
        home: Builder(
          builder: (context) => CupertinoButton(
            onPressed: () async =>
                results.add(await ensureAiConsent(context, fake.repository)),
            child: const Text('KI'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('KI'));
    await tester.pump();
    await tester.tap(find.text('KI'));
    await tester.pump();
    expect(results, [false]);

    fake.service.statusGate!.complete();
    await tester.pumpAndSettle();
    expect(find.text(aiConsentTitle), findsOneWidget);
    expect(fake.service.statusCalls, 1);
    await tester.tap(find.text('Zustimmen'));
    await tester.pumpAndSettle();
    expect(results, [false, true]);
  });

  testWidgets('without a consent repository nothing is asked', (tester) async {
    final results = await pumpGate(tester, null);
    expect(results, [true]);
    expect(find.text(aiConsentTitle), findsNothing);
  });
}
