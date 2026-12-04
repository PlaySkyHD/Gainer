import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/api/ai_consent_api_models.dart';
import '../../services/api/api_client.dart';

/// Endpunkte der KI-Zustimmung (`/api/v1/account/ai-consent`).
abstract interface class AiConsentService {
  Future<ApiAiConsent> status();

  Future<ApiAiConsent> grant(int version);

  Future<void> revoke();
}

class ApiAiConsentService implements AiConsentService {
  const ApiAiConsentService(this.api);

  final ApiClient api;

  @override
  Future<ApiAiConsent> status() => api.getAiConsent();

  @override
  Future<ApiAiConsent> grant(int version) => api.grantAiConsent(version);

  @override
  Future<void> revoke() => api.revokeAiConsent();
}

/// Zustimmung des angemeldeten Kontos zur KI-Auswertung durch OpenAI.
///
/// Der Stand liegt nur im Speicher: Der `AccountScope` erzeugt das
/// Repository je Konto und verwirft es beim Abmelden oder Kontowechsel.
/// Maßgeblich bleibt der Server; ein `ai_consent_required` im Lauf verwirft
/// den bekannten Stand ([invalidate]).
class AiConsentRepository {
  AiConsentRepository({
    required this.service,
    required this.online,
    required this.openPrivacyPolicy,
  });

  final AiConsentService service;

  /// Das Konto ist mit Verbindung geöffnet; sonst gibt es keine KI.
  final bool online;

  /// Öffnet die Datenschutzerklärung (Dialog und Seite „Datenschutz“).
  final Future<void> Function() openPrivacyPolicy;

  final ValueNotifier<bool?> _granted = ValueNotifier<bool?>(null);
  Future<bool>? _loading;
  int _currentVersion = 1;
  bool _disposed = false;

  /// `null`: unbekannt (noch nicht geladen oder verworfen).
  ValueListenable<bool?> get granted => _granted;

  bool get isGranted => _granted.value ?? false;

  /// Bekannter Stand oder ein Laden vom Server; gleichzeitige Aufrufe
  /// teilen sich eine Anfrage.
  Future<bool> status() {
    final known = _granted.value;
    if (known != null) return Future.value(known);
    return refresh();
  }

  /// Lädt den Stand immer neu vom Server.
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

  /// Stimmt der aktuellen Fassung zu.
  Future<void> grant() async {
    _apply(await service.grant(_currentVersion));
  }

  /// Widerruft die Zustimmung.
  Future<void> revoke() async {
    await service.revoke();
    _set(false);
  }

  void _apply(ApiAiConsent consent) {
    _currentVersion = consent.currentVersion;
    _set(consent.granted);
  }

  /// Antworten, die nach dem Abmelden eintreffen, ändern nichts mehr.
  void _set(bool? granted) {
    if (!_disposed) _granted.value = granted;
  }

  /// Der Server meldete fehlende Zustimmung; der bekannte Stand gilt nicht
  /// mehr.
  void invalidate() => _set(null);

  void dispose() {
    _disposed = true;
    _granted.dispose();
  }
}

/// Der Server lehnte eine KI-Anfrage ohne Zustimmung ab.
bool isAiConsentRequired(Object error) => switch (error) {
  ApiException(code: aiConsentRequiredCode) => true,
  _ => false,
};

const aiConsentRequiredCode = 'ai_consent_required';
