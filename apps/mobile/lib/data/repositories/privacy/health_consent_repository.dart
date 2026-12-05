import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/api/health_consent_api_models.dart';
import '../../services/api/api_client.dart';

/// Endpunkte der Einwilligung in die Verarbeitung von Gesundheitsdaten
/// (`/api/v1/account/health-consent`). Den Widerruf führt der
/// `MobileAuthController` aus, weil er das Konto danach schließt.
abstract interface class HealthConsentService {
  Future<ApiHealthConsent> status();

  Future<ApiHealthConsent> grant(int version);
}

class ApiHealthConsentService implements HealthConsentService {
  const ApiHealthConsentService(this.api);

  final ApiClient api;

  @override
  Future<ApiHealthConsent> status() => api.getHealthConsent();

  @override
  Future<ApiHealthConsent> grant(int version) =>
      api.grantHealthConsent(version);
}

/// Einwilligung des angemeldeten Kontos in die Verarbeitung von
/// Gesundheitsdaten.
///
/// Der Stand liegt nur im Speicher: Der `AccountScope` erzeugt das
/// Repository je Konto und verwirft es beim Abmelden oder Kontowechsel.
/// `null` heißt unbekannt (offline, noch nicht geladen oder Fehler) und
/// blockiert die App nicht; der Server setzt die Einwilligung durch. Jedes
/// `health_consent_required` einer beliebigen Anfrage setzt den Stand auf
/// `false` ([markRequired]).
class HealthConsentRepository {
  HealthConsentRepository({
    required this.service,
    required this.online,
    required this.openPrivacyPolicy,
    this.onGranted,
  });

  final HealthConsentService service;

  /// Das Konto ist mit Verbindung geöffnet; ohne geht weder Laden noch
  /// Einwilligen.
  final bool online;

  /// Öffnet die Datenschutzerklärung.
  final Future<void> Function() openPrivacyPolicy;

  /// Läuft, sobald die Einwilligung erteilt ist, etwa um wartende
  /// Änderungen zu senden.
  final void Function()? onGranted;

  final ValueNotifier<bool?> _granted = ValueNotifier<bool?>(null);
  Future<bool>? _loading;
  int _currentVersion = 1;
  DateTime? _grantedAt;
  bool _disposed = false;

  /// `null`: unbekannt; `false`: Einwilligung fehlt laut Server.
  ValueListenable<bool?> get granted => _granted;

  /// Zeitpunkt der gültigen Einwilligung, wenn der Server ihn geliefert hat.
  DateTime? get grantedAt => _grantedAt;

  /// Lädt den Stand vom Server; gleichzeitige Aufrufe teilen sich eine
  /// Anfrage.
  Future<bool> refresh() {
    final running = _loading;
    if (running != null) return running;
    final load = _load();
    _loading = load;
    return load.whenComplete(() {
      if (identical(_loading, load)) _loading = null;
    });
  }

  Future<bool> _load() async {
    final consent = await service.status();
    _apply(consent);
    return consent.granted;
  }

  /// Willigt in die aktuelle Fassung ein. Liefert der Server eine neuere
  /// Fassung (`health_consent_version_mismatch`), lädt die App den Stand und
  /// versucht es einmal mit der aktuellen Fassung.
  Future<void> grant() async {
    ApiHealthConsent consent;
    try {
      consent = await service.grant(_currentVersion);
    } on ApiException catch (error) {
      if (error.code != healthConsentVersionMismatchCode) rethrow;
      _apply(await service.status());
      consent = await service.grant(_currentVersion);
    }
    final wasGranted = _granted.value ?? false;
    _apply(consent);
    if (consent.granted && !wasGranted && !_disposed) onGranted?.call();
  }

  void _apply(ApiHealthConsent consent) {
    _currentVersion = consent.currentVersion;
    _grantedAt = consent.granted ? consent.grantedAt : null;
    _set(consent.granted);
  }

  /// Der Server lehnte eine Anfrage mit `health_consent_required` ab.
  void markRequired() {
    _grantedAt = null;
    _set(false);
  }

  /// Antworten, die nach dem Abmelden eintreffen, ändern nichts mehr.
  void _set(bool? granted) {
    if (!_disposed) _granted.value = granted;
  }

  void dispose() {
    _disposed = true;
    _granted.dispose();
  }
}

const healthConsentVersionMismatchCode = 'health_consent_version_mismatch';
