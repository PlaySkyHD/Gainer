import 'dart:async';

import 'package:gainer_mobile/data/models/api/ai_consent_api_models.dart';
import 'package:gainer_mobile/data/repositories/privacy/ai_consent_repository.dart';
import 'package:gainer_mobile/data/services/api/api_client.dart';

/// KI-Zustimmung im Speicher; zählt Aufrufe und kann Fehler oder Warten
/// vorgeben.
class FakeAiConsentService implements AiConsentService {
  FakeAiConsentService({this.granted = false});

  bool granted;
  int statusCalls = 0;
  final grants = <int>[];
  int revokeCalls = 0;
  Object? statusFailure;
  Object? grantFailure;
  Object? revokeFailure;

  /// Hält [status] an, bis der Test sie abschließt.
  Completer<void>? statusGate;

  ApiAiConsent get _current => ApiAiConsent(
    granted: granted,
    currentVersion: 1,
    version: granted ? 1 : null,
  );

  @override
  Future<ApiAiConsent> status() async {
    statusCalls++;
    await statusGate?.future;
    if (statusFailure case final failure?) throw failure;
    return _current;
  }

  @override
  Future<ApiAiConsent> grant(int version) async {
    grants.add(version);
    if (grantFailure case final failure?) throw failure;
    granted = true;
    return _current;
  }

  @override
  Future<void> revoke() async {
    revokeCalls++;
    if (revokeFailure case final failure?) throw failure;
    granted = false;
  }
}

/// Repository mit [FakeAiConsentService] und zählendem Öffner der
/// Datenschutzerklärung.
typedef FakeAiConsent = ({
  AiConsentRepository repository,
  FakeAiConsentService service,
  List<int> opened,
});

FakeAiConsent fakeAiConsent({bool granted = false, bool online = true}) {
  final service = FakeAiConsentService(granted: granted);
  final opened = <int>[];
  final repository = AiConsentRepository(
    service: service,
    online: online,
    openPrivacyPolicy: () async => opened.add(1),
  );
  return (repository: repository, service: service, opened: opened);
}

const networkFailure = ApiException(
  statusCode: null,
  code: 'network_error',
  message: 'offline',
);
