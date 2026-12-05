import 'dart:async';

import 'package:gainer_mobile/data/models/api/health_consent_api_models.dart';
import 'package:gainer_mobile/data/repositories/privacy/health_consent_repository.dart';

/// Einwilligung in die Verarbeitung von Gesundheitsdaten im Speicher;
/// zählt Aufrufe und kann Fehler oder Warten vorgeben. Standard: erteilt.
class FakeHealthConsentService implements HealthConsentService {
  FakeHealthConsentService({this.granted = true, this.currentVersion = 1});

  bool granted;
  int currentVersion;
  int statusCalls = 0;
  final grants = <int>[];
  Object? statusFailure;
  Object? grantFailure;

  /// Hält [grant] an, bis der Test sie abschließt.
  Completer<void>? grantGate;

  static final grantedAtValue = DateTime.utc(2026, 12, 4, 9, 30);

  ApiHealthConsent get _current => ApiHealthConsent(
    granted: granted,
    currentVersion: currentVersion,
    version: granted ? currentVersion : null,
    grantedAt: granted ? grantedAtValue : null,
  );

  @override
  Future<ApiHealthConsent> status() async {
    statusCalls++;
    if (statusFailure case final failure?) throw failure;
    return _current;
  }

  @override
  Future<ApiHealthConsent> grant(int version) async {
    grants.add(version);
    await grantGate?.future;
    if (grantFailure case final failure?) throw failure;
    granted = true;
    return _current;
  }
}

/// Repository mit [FakeHealthConsentService], zählendem Öffner der
/// Datenschutzerklärung und zählendem Rückruf nach der Einwilligung.
typedef FakeHealthConsent = ({
  HealthConsentRepository repository,
  FakeHealthConsentService service,
  List<int> opened,
  List<int> grantedCallbacks,
});

FakeHealthConsent fakeHealthConsent({bool granted = true, bool online = true}) {
  final service = FakeHealthConsentService(granted: granted);
  final opened = <int>[];
  final grantedCallbacks = <int>[];
  final repository = HealthConsentRepository(
    service: service,
    online: online,
    openPrivacyPolicy: () async => opened.add(1),
    onGranted: () => grantedCallbacks.add(1),
  );
  return (
    repository: repository,
    service: service,
    opened: opened,
    grantedCallbacks: grantedCallbacks,
  );
}
