# Tasks

## 1. Backend

- [x] 1.1 `AiConsent`, `AiConsentPolicy` (Version 1) und `IAiConsents` in `Gainer.Core.Ai`; Unit-Test für `IsCurrent` mit fehlender, alter und aktueller Version
- [x] 1.2 Mapping in `AppDbContext` (`ai.ai_consents`, PK/FK `UserId`, Cascade), Migration `AddAiConsents`, Store `AiConsentStore` mit Upsert, Lesen und Widerruf; Integrationstest mit zwei Nutzern
- [x] 1.3 `AiConsentController` mit `GET`/`PUT`/`DELETE /api/v1/account/ai-consent` und `422 ai_consent_version_mismatch`; Integrationstest für Idempotenz, 422 und Isolation über HTTP
- [x] 1.4 Resource-Filter `RequireAiConsent` an den drei KI-Aktionen mit `403 ai_consent_required`; Integrationstest: ohne Zustimmung und mit alter Version kein Aufruf des Fake-Providers und kein Kontingentverbrauch, mit Zustimmung wie bisher
- [x] 1.5 OpenAPI neu erzeugen (`dotnet build`), Kompatibilitätsprüfung ohne Eintrag in `accepted-breaking-changes.json`

## 2. App

- [x] 2.1 `ApiClient`: `getAiConsent`, `grantAiConsent`, `revokeAiConsent`; Test in `api_client_test.dart`
- [x] 2.2 `AiConsentRepository` im `AccountScope`; Unit-Tests für Cache, Verwerfen, Erteilen, Widerruf
- [x] 2.3 Dialog und `ensureAiConsent`; Widget-Tests für Zustimmen, Abbrechen, Datenschutzerklärung und Fehler beim Speichern
- [x] 2.4 Ernährung: Abfrage vor Text-/Diktat-Schätzung, Foto und Etikett, alte `_confirm`-Dialoge entfernt, Wiederholung nach `403` genau einmal im ViewModel; Tests angepasst und ergänzt
- [x] 2.5 Muskelvorschlag: Abfrage vor dem Sheet und Wiederholung nach `403` im Sheet; Widget-Tests
- [x] 2.6 Unterseite „Datenschutz“ mit Link und Schalter (Laden, offline, Widerruf, Fehler beim Widerruf); Widget-Tests inklusive Textgröße 2
- [ ] 2.7 Goldens für Dialog und Unterseite (hell, dunkel, Textgröße 2) über `goldens.yml`
- [ ] 2.8 `flutter analyze`, `dart format` und betroffene Testordner grün

## 3. Edge und Abschluss

- [x] 3.1 Satz zu Zustimmung und Widerruf im Caddyfile und Prüfung im Edge-Smoke der CI
- [x] 3.2 `openspec validate ai-consent --strict` grün

## Workflow follow-up

- Change vor dem Merge archivieren und `openspec validate --specs --strict` ausführen.
