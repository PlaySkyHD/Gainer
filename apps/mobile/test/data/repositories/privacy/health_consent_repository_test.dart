import 'package:flutter_test/flutter_test.dart';
import 'package:gainer_mobile/data/models/api/health_consent_api_models.dart';
import 'package:gainer_mobile/data/repositories/privacy/health_consent_repository.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';

import '../../../support/fake_ai_consent.dart' show networkFailure;
import '../../../support/fake_health_consent.dart';

void main() {
  test('starts unknown and loads the server state', () async {
    final fake = fakeHealthConsent(granted: false);
    expect(fake.repository.granted.value, isNull);

    expect(await fake.repository.refresh(), isFalse);
    expect(fake.repository.granted.value, isFalse);
    expect(fake.repository.grantedAt, isNull);
  });

  test('concurrent loads share one request', () async {
    final fake = fakeHealthConsent();
    await Future.wait([fake.repository.refresh(), fake.repository.refresh()]);
    expect(fake.service.statusCalls, 1);
    expect(fake.repository.granted.value, isTrue);
    expect(fake.repository.grantedAt, FakeHealthConsentService.grantedAtValue);
  });

  test('a failed load keeps the state unknown', () async {
    final fake = fakeHealthConsent();
    fake.service.statusFailure = networkFailure;
    await expectLater(fake.repository.refresh(), throwsA(networkFailure));
    expect(fake.repository.granted.value, isNull);
  });

  test('grant sends the current version and calls back once', () async {
    final fake = fakeHealthConsent(granted: false);
    fake.service.currentVersion = 3;
    await fake.repository.refresh();

    await fake.repository.grant();

    expect(fake.service.grants, [3]);
    expect(fake.repository.granted.value, isTrue);
    expect(fake.grantedCallbacks, [1]);
  });

  test('a failed grant changes nothing', () async {
    final fake = fakeHealthConsent(granted: false);
    await fake.repository.refresh();
    fake.service.grantFailure = networkFailure;

    await expectLater(fake.repository.grant(), throwsA(networkFailure));

    expect(fake.repository.granted.value, isFalse);
    expect(fake.grantedCallbacks, isEmpty);
  });

  test('a version mismatch reloads and grants the current version', () async {
    final service = _MismatchOnceService();
    final repository = HealthConsentRepository(
      service: service,
      online: true,
      openPrivacyPolicy: () async {},
    );

    await repository.grant();

    expect(service.grants, [1, 2]);
    expect(repository.granted.value, isTrue);
  });

  test('health_consent_required from any request marks consent missing', () {
    final fake = fakeHealthConsent();
    fake.repository.markRequired();
    expect(fake.repository.granted.value, isFalse);
  });

  test('changes after dispose are ignored', () async {
    final fake = fakeHealthConsent();
    final load = fake.repository.refresh();
    fake.repository.dispose();
    await load;
    fake.repository.markRequired();
  });
}

class _MismatchOnceService extends FakeHealthConsentService {
  _MismatchOnceService() : super(granted: false, currentVersion: 2);

  @override
  Future<ApiHealthConsent> grant(int version) async {
    if (version != currentVersion) {
      grants.add(version);
      throw const ApiException(
        statusCode: 422,
        code: healthConsentVersionMismatchCode,
        message: 'mismatch',
      );
    }
    return super.grant(version);
  }
}
