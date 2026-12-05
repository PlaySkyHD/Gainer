# Tasks

## 1. Backend: Einwilligung und Widerruf

- [x] 1.1 `HealthConsent`, `HealthConsentPolicy`, `HealthConsentStatus`, `IHealthConsents` in `Gainer.Core.Access` (D1); Unit-Test der Policy einschließlich erhöhter `CurrentVersion` und Widerruf. Prüfung: `HealthConsentPolicyTests`.
- [x] 1.2 Tabelle `identity.health_consents`, Migration `AddHealthConsents`, `HealthConsentStore` (Upsert, Widerruf nach D4), Löschschritt `Owned<HealthConsent>()`. Prüfung: `ModelSnapshotTests`, `PendingMigrationCheckTests`, `AccountDeletionCoverageTests`, `AccountDeletionTests`.
- [x] 1.3 `HealthConsentController` (`GET`/`PUT`/`DELETE /api/v1/account/health-consent`), Verträge, Problemcodes `health_consent_version_mismatch` und `last_account_operator`; OpenAPI aktualisiert. Prüfung: `HealthConsentApiTests` (Erteilen, ältere Fassung, falsche Fassung, Widerruf deaktiviert und widerruft App- und Connector-Sitzung, Refresh liefert `account_deactivated`, letzter Admin 409 ohne Änderung, Isolation zwischen zwei Konten).
- [x] 1.4 `AccountDeletionRequest`, `IAccountDeletionRequests`, `AccountDeletionRequestStore` (D4), Tabelle `identity.account_deletion_requests` in derselben Migration, Löschschritt, Reaktivierung entfernt die Markierung; `AccountDeletionRequestController` (`POST /api/v1/account/deletion-request`). Prüfung: `HealthConsentApiTests` (Löschanfrage sperrt und markiert, Wiederholung behält die erste Markierung, letzter Admin 409, Reaktivierung entfernt die Markierung, scheiternde Markierung lässt Konto und Einwilligung unverändert).

## 2. Backend: Durchsetzung

- [x] 2.1 `AllowWithoutHealthConsentAttribute`, `HealthConsentEndpointRules.Classify`, `HealthConsentEnforcementMiddleware` nach `UseAuthorization` (D2); Attribut an den ausgenommenen Controllern. Prüfung: `HealthConsentApiTests` (Fachendpunkt und Sync-Push ohne Einwilligung 403 ohne Übernahme, MCP 403 ohne `WWW-Authenticate`, ausgenommene Routen funktionieren, nach `PUT` wieder 200).
- [x] 2.2 Routen-Wächtertest mit ausdrücklichen Listen anonymer und ausgenommener Routen (D3). Prüfung: `HealthConsentApiTests.EveryAnonymousOrExemptRouteIsListed`, `AnUnlistedExemptRouteTurnsTheGuardRed`.
- [x] 2.3 Bestehende Integrationstests, die Fachendpunkte aufrufen, erteilen die Einwilligung beim Anlegen des Testkontos. Prüfung: betroffene Integrationstests grün (CI-Job „Backend“ am PR-Head).

## 3. Backend: Kontoverwaltung

- [x] 3.1 `AccountIdentitySummary` und `AccountSummaryResponse` mit `deletionRequestedAt`/`deletionRequestReason`, markierte Konten zuerst; Zähler `GET …/accounts/deletion-requests/count` (D5). Prüfung: `HealthConsentApiTests` (Grund und Zeitpunkt, Reihenfolge, keine Fitnessdaten, Zähler, Nicht-Admin 403).

## 4. App

- [x] 4.1 API-Client und Modelle: `getHealthConsent`, `grantHealthConsent`, `revokeHealthConsent`; Fehlercode `health_consent_required`; `healthConsentRevokedAt` in der Kontoliste. Prüfung: `test/data/api/api_client_test.dart`.
- [x] 4.2 `HealthConsentRepository` je Konto; `health_consent_required` setzt den Stand auf fehlend. Prüfung: `test/data/repositories/privacy/health_consent_repository_test.dart`.
- [x] 4.3 `HealthConsentScreen` als Gate vor der Shell (nach Einladung, bestehende Konten, Ablehnen meldet ab, Laden, Fehler mit „Erneut versuchen“, offline „Online erforderlich“, Textgröße 2 ohne Überlauf, nichts vorausgewählt). Prüfung: `test/ui/privacy/health_consent_screen_test.dart`, `test/ui/access/auth_screen_test.dart`.
- [x] 4.4 Sync behält die Outbox bei `health_consent_required` und sendet nach der Einwilligung. Prüfung: passender Sync-Test unter `test/data/`.
- [x] 4.5 Mehr → Datenschutz: Abschnitt „Gesundheitsdaten“ mit Widerruf (rote Rückfrage, Abmelden wie gesperrt, Hinweis bei `last_account_operator`). Prüfung: `test/ui/privacy/privacy_screen_test.dart`, `mobile_auth_controller_test.dart`.
- [x] 4.6 Kontoverwaltung zeigt „Löschung angefordert“ mit Grund. Prüfung: `test/ui/access/account_operator_screen_test.dart`; Goldens bei Bedarf über `goldens.yml`.
- [x] 4.7 „Konto löschen …“ unter Mehr → Datenschutz (rote Rückfrage, Abmelden wie gesperrt, offline „Online erforderlich“, Fehler mit „Erneut versuchen“, Hinweis bei `last_account_operator`). Prüfung: `test/ui/privacy/privacy_screen_test.dart`.
- [x] 4.8 Admin-Banner „… wartet/warten auf Löschung“ mit Zählerabfrage nur für Admins beim Öffnen und im Vordergrund; Tipp öffnet die Kontoverwaltung. Prüfung: Widget-Test des Banners.

## 5. Datenschutzseite und Runbook

- [x] 5.1 `deploy/Caddyfile` `/datenschutz` nach D7; Edge-Smoke in `ci.yml` prüft die neuen Sätze und nicht mehr „als geplant“ (Beleg: CI-Job am PR-Head).
- [x] 5.2 `deploy/RUNBOOK.md`: angeforderte Löschungen, Prüfkonto mit Gesundheits-Einwilligung, `403` für ältere App-Versionen, Review Notes (DE/EN) mit „Mehr → Datenschutz → Konto löschen“ unter 4000 Byte. Prüfung: Diff und `openspec validate --specs --strict`.
