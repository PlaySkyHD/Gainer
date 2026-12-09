# Tasks

## 1. Backend: Datenmodell und Senden

- [x] 1.1 `FeedbackEntry`, Regeln und `IFeedbackService` in `Gainer.Core/Feedback`; Konfiguration in `AppDbContext` (Check-Constraints, Indizes, Cascade) und Migration `AddUserFeedback`. Prüfung: `FeedbackTests` (Speichern, Isolation mit zwei Nutzern).
- [x] 1.2 `FeedbackService` mit Validierung (Text 1–2000 nach Trim, Bereich/Client ≤ 100) und Rate-Limit 10 je 24 h unter Advisory-Sperre. Prüfung: `FeedbackTests` (Kriterien 2, 3).
- [x] 1.3 `POST /api/v1/feedback` mit Verträgen in `Gainer.Contracts`, `201`/`400`/`429`, Gesundheits-Einwilligung nicht ausgenommen; OpenAPI neu erzeugt. Prüfung: `FeedbackTests` (Kriterien 1, 2, 3, 6).

## 2. Backend: Admin

- [x] 2.1 `IFeedbackReviewService` mit `IgnoreQueryFilters`, E-Mail, Vorschau, Anzahl `new`, Detail setzt `seen`, Statuswechsel über `ExecuteUpdateAsync`. Controller `AccountOperatorFeedbackController`. Prüfung: `AccountAdministrationApiTests.Feedback` und `FeedbackTests` (Kriterien 7, 8 API-Teil; Rolle aus der DB nach Entzug; Connector-Token `401`).

## 3. Backend: Löschung und Export

- [x] 3.1 `FeedbackCleanupWorker` und `RemoveExpiredAsync`. Prüfung: `FeedbackRetentionTests` (Kriterium 10).
- [x] 3.2 `Owned<FeedbackEntry>()` in `AccountDeletionService`; Abschnitt `feedback` im Export, Schemaversion 2. Prüfung: `AccountDeletionCoverageTests`, `AccountDeletionTests`, `AccountDataExportTests` (Kriterium 11).

## 4. MCP

- [x] 4.1 `GainerFeedbackTools.submit_feedback` mit Bestätigung, Dedup, Client aus der Connector-Session und Rate-Limit-Fehler; Filterausnahme für Verbindungen ohne Schreibrecht. Prüfung: `ConnectorFlowTests` (Kriterien 3–6; `ExpectedTools`, `ExpectedWriteTools`, nur lesende Liste).
- [x] 4.2 `GainerMcpGuidance.Instructions`, Skill `fitness-data-principles` (Zeile in „Log and change data“) und `.agents/instructions/security.instructions.md`. Prüfung: `ConnectorFlowTests` (Kriterium 15).

## 5. App

- [x] 5.1 Pigeon-Methode `appVersion()` (Dart-Port, iOS-Implementierung, Fake). Prüfung: Unit-Test des Ports; Swift-Teil belegt die PR-CI (iOS-Build).
- [x] 5.2 `MealDictationController` zu einem gemeinsamen `DictationController` verallgemeinern. Prüfung: bestehende Diktat-Tests von „Mahlzeit schätzen“ unverändert grün (Kriterium 12, letzter Teil).
- [x] 5.3 `FeedbackRepository` und `FeedbackScreen` mit Zeile „Feedback senden“ unter „Mehr → Info“. Prüfung: `test/ui/feedback/feedback_screen_test.dart` (Kriterien 1, 2, 12, 13; große Schrift).
- [x] 5.4 `findUnitValues` und `buildGitHubIssueUrl` als reine Funktionen. Prüfung: Unit-Tests (Kriterien 8 URL-Teil, 9).
- [x] 5.5 `FeedbackReviewRepository`, Zeile „Feedback“ in der Kontoverwaltung, Liste mit Segmenten und Detail mit Übernehmen und Verwerfen. Prüfung: Widget-Tests (Kriterien 8, 9; große Schrift).

## 6. Datenschutz und Plattform

- [x] 6.1 `deploy/Caddyfile` (Datenschutz: Daten, Rechtsgrundlage, Speicherdauer, Empfänger, Hinweis), `Runner/PrivacyInfo.xcprivacy` (`NSPrivacyCollectedDataTypeCustomerSupport`), `Runner/Info.plist` (Mikrofon, Spracherkennung). Prüfung: Kriterium 14 im Review; `plutil`-Lint im iOS-CI-Job.

## 7. Abschluss

- [x] 7.1 `dotnet test` der betroffenen Klassen, `flutter analyze`, `flutter test` der betroffenen Bereiche, `openspec validate --strict`, Komplexitätsprüfungen, `graphify update .`.
