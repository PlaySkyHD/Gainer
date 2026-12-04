import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/repositories/privacy/ai_consent_repository.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';

import '../../../support/fake_ai_consent.dart';

void main() {
  test('loads once, then answers from memory', () async {
    final fake = fakeAiConsent(granted: true);
    expect(fake.repository.granted.value, isNull);
    expect(fake.repository.isGranted, isFalse);

    expect(await fake.repository.status(), isTrue);
    expect(await fake.repository.status(), isTrue);
    expect(fake.service.statusCalls, 1);
    expect(fake.repository.isGranted, isTrue);
  });

  test('concurrent first reads share one request', () async {
    final fake = fakeAiConsent();
    fake.service.statusGate = Completer<void>();
    final first = fake.repository.status();
    final second = fake.repository.status();
    fake.service.statusGate!.complete();

    expect(await Future.wait([first, second]), [false, false]);
    expect(fake.service.statusCalls, 1);
  });

  test('grant sends the current version and revoke clears it', () async {
    final fake = fakeAiConsent();
    await fake.repository.status();

    await fake.repository.grant();
    expect(fake.service.grants, [1]);
    expect(fake.repository.isGranted, isTrue);

    await fake.repository.revoke();
    expect(fake.service.revokeCalls, 1);
    expect(fake.repository.granted.value, isFalse);
  });

  test('a failed revoke keeps the known consent', () async {
    final fake = fakeAiConsent(granted: true);
    await fake.repository.status();
    fake.service.revokeFailure = networkFailure;

    await expectLater(fake.repository.revoke(), throwsA(networkFailure));
    expect(fake.repository.isGranted, isTrue);
  });

  test('invalidate forgets the known state and reloads next time', () async {
    final fake = fakeAiConsent(granted: true);
    await fake.repository.status();
    fake.service.granted = false;

    fake.repository.invalidate();
    expect(fake.repository.granted.value, isNull);
    expect(await fake.repository.status(), isFalse);
    expect(fake.service.statusCalls, 2);
  });

  test('a new account starts without known consent', () async {
    // Der AccountScope erzeugt das Repository je Konto; nichts bleibt liegen.
    final first = fakeAiConsent(granted: true);
    await first.repository.status();
    first.repository.dispose();

    final second = fakeAiConsent();
    expect(second.repository.granted.value, isNull);
    expect(await second.repository.status(), isFalse);
  });

  test('an answer after sign-out changes nothing', () async {
    final fake = fakeAiConsent(granted: true);
    fake.service.statusGate = Completer<void>();
    final pending = fake.repository.status();
    fake.repository.dispose();
    fake.service.statusGate!.complete();

    expect(await pending, isTrue);
  });

  test('only ai_consent_required counts as missing consent', () {
    expect(
      isAiConsentRequired(
        const ApiException(
          statusCode: 403,
          code: 'ai_consent_required',
          message: 'x',
        ),
      ),
      isTrue,
    );
    expect(isAiConsentRequired(networkFailure), isFalse);
    expect(isAiConsentRequired(StateError('x')), isFalse);
  });
}
