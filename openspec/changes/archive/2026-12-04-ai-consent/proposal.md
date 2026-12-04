# Proposal

## Why

Fotos und Texte gehen zur Auswertung an OpenAI. Die bisherigen Dialoge vor Foto und Etikett nennen nur den „Gainer-Dienst“, Text-Schätzung und Muskelvorschlag laufen ganz ohne Hinweis. Externe TestFlight-Tester und Apples Prüfung sollen sehen, dass ein Drittanbieter beteiligt ist, einmal zustimmen und die Zustimmung jederzeit widerrufen können (Issue #634, Teil von #628).

## What Changes

- Neue kontobezogene, versionierte KI-Zustimmung (aktuelle Fassung `1`) in einer eigenen Tabelle, nicht im Sync-Profil.
- Neue Endpunkte `GET`, `PUT` und `DELETE /api/v1/account/ai-consent`; `PUT` mit anderer als der aktuellen Version antwortet `422 ai_consent_version_mismatch`.
- Die drei KI-Endpunkte (`POST /api/v1/nutrition/meal-estimates`, `POST /api/v1/nutrition/label-scans`, `POST /api/v1/exercises/muscle-suggestions`) antworten ohne gültige Zustimmung mit `403 ai_consent_required`, bevor Kontingent, Bildprüfung oder Provider angefasst werden. **BREAKING** für ältere App-Versionen: sie erhalten `403`, bis der Nutzer in einer neuen Version zustimmt (für TestFlight hingenommen). Der OpenAPI-Vertrag bekommt nur neue Pfade, Schemas und Antwortcodes.
- Die App fragt vor Text-, Diktat- und Foto-Schätzung, Etiketten-Scan und Muskelvorschlag einmal nach der Zustimmung („KI-Auswertung erlauben?“); die bisherigen Dialoge vor jedem Foto und Etikett entfallen. Ein `403 ai_consent_required` im Lauf zeigt den Dialog erneut und wiederholt die Anfrage nach „Zustimmen“ genau einmal.
- „Mehr → Datenschutz“ öffnet eine Unterseite mit der Datenschutzerklärung und dem Schalter „Fotos und Texte an OpenAI senden“.
- Die Datenschutzseite am Edge nennt Zustimmung und Widerruf.

Non-Goals: Zustimmung für Barcode, Open Food Facts, BLS oder manuelle Eingabe; MCP-Tool für die Zustimmung (MCP ruft OpenAI nie auf, und die Zustimmung soll die Person selbst in der App geben); Überarbeitung der Datenschutzerklärung nach Art. 13 (#645); Runbook-Texte (#636).

Security: Der Nutzer kommt ausschließlich aus der Sitzung; Lesen und Ändern fremder Zustimmungen ist ausgeschlossen. Ohne Zustimmung erreicht keine Anfrage den Provider, und es wird kein Kontingent verbraucht. Die Zustimmung speichert nur Version und Zeitpunkt, keine Inhalte. Keine neue Dependency.

Phase: private Kernjourney (Voraussetzung für externes TestFlight).

## Capabilities

### New Capabilities

### Modified Capabilities
- `ai-meal-estimation`: Die Fotoverarbeitung verlangt statt eines Hinweises vor jedem Foto eine kontobezogene, widerrufbare Zustimmung; neue Anforderung zur Zustimmung für alle KI-Funktionen mit Endpunkten, Durchsetzung und Verwaltung unter „Mehr → Datenschutz“.
- `exercise-catalog`: Der Muskelvorschlag mit KI braucht dieselbe Zustimmung.
- `ios-app`: „Datenschutz“ unter „Mehr“ öffnet eine Unterseite mit Link und Schalter; die Datenschutzseite am Edge nennt Zustimmung und Widerruf.

## Impact

- Backend: neue Entity `AiConsent` in `Gainer.Core`, `AppDbContext`-Mapping und EF-Migration `AddAiConsents` (Tabelle `ai.ai_consents`), Store in `Gainer.Infrastructure`, `AiConsentController`, Filter `RequireAiConsent` an `NutritionController` und `MuscleSuggestionsController`, `contracts/openapi/Gainer.Api.json`.
- App: `ApiClient`, neues `AiConsentRepository` im `AccountScope`, gemeinsamer Zustimmungsdialog, `nutrition_screen_cupertino.dart`, `NutritionViewModel`, `exercise_editor_screen.dart`, `muscle_ai_sheet.dart`, `mobile_shell.dart` mit neuer Unterseite „Datenschutz“.
- Edge: `deploy/Caddyfile` (ein Satz), Edge-Smoke in `.github/workflows/ci.yml`.
- Privacy Manifest (`PrivacyInfo.xcprivacy`) unverändert: Gesammelte Datentypen und Zwecke ändern sich nicht, die Zustimmung schränkt nur ein, wann sie übertragen werden.
