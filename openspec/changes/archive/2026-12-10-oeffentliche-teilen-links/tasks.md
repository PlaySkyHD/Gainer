# Tasks

## 1. Regeln

- [x] 1.1 Ausnahme Teilen-Links in `.agents/instructions/security.instructions.md` (nach der Isolationsregel und bei öffentlichen Endpunkten) und in `openspec/config.yaml` eintragen; Prüfung `openspec validate --strict` und Review gegen Issue #824

## 2. Vorwerte und Körperkarte

- [x] 2.1 `PreviousValues.cs` als Port von `previousValuesFor` mit Fixture `contracts/fixtures/previous-values.json` (jede Quelle, Aufwärmsätze, fehlender Vorwert, Übung zweimal, gelöschtes und späteres Training); Prüfung `PreviousValuesFixtureTests` (C#) und `previous_values_fixture_test.dart`
- [x] 2.2 `_BodyMapGeometry` nach `lib/domain/models/training/body_map_geometry.dart` verschieben, `body_map.dart` nutzt sie; Generator `tool/export_body_map.dart` schreibt `src/Gainer.Api/Sharing/body-map.json`; Prüfung Drift-Test `body_map_export_test.dart` und unveränderte Goldens der Körperkarte

## 3. Datenmodell und Dienst

- [x] 3.1 `ShareLink`, `ShareLinkRules` und Schnittstellen in `Gainer.Core/Sharing`, Konfiguration in `AppDbContext`, Migration `AddShareLinks`; Prüfung `ModelSnapshotTests`, `PendingMigrationCheckTests`, `PersistenceModelTests`
- [x] 3.2 `ShareLinkStore` (Erstellen mit Token und Hash, Obergrenze 50 mit Sperre, Liste, Beenden, Lookup per Hash nur für aktive Konten, Aufräumen) und `ShareLinkCleanupWorker`; Prüfung `ShareLinkStoreTests` mit zwei Nutzern (Hash statt Token, Ablauf, Obergrenze, fremde Ids, Aufräumen, gesperrtes Konto)
- [x] 3.3 Löschung, Export (`shareLinks`), Widerruf, Löschanfrage und Deaktivierung entfernen bzw. nennen Links; Prüfung `AccountDeletionCoverageTests`, `AccountDataExportTests`, `ShareLinkAccountTests`

## 4. Momentaufnahme

- [x] 4.1 Trainingsteil: `IShareTrainingSource` (Infrastruktur) und `ShareWorkoutSnapshots` (Core) mit Kennzahlen, Bestwerten, Muskeln, Satztabellen mit Vorwerten, Volumenvergleich desselben Plans und den Regeln zu Körpergewicht und Notizen; Prüfung `ShareWorkoutSnapshotsTests` (Unit) und `ShareSnapshotTests` (Postgres)
- [x] 4.2 Tagesteil im `ShareSnapshotBuilder` über die Abfragen der MCP-Tools (Ernährung, Ziel mit Ausgleich, Wasser, Koffein, Aktivität, Gewicht, Herleitung, Cardio) mit den Regeln zu Mahlzeiten und Körpergewicht; Prüfung `ShareSnapshotTests` je Schalter: ausgeblendete Werte fehlen im JSON

## 5. Seite

- [x] 5.1 `SharePage` mit Stil, Skript, SVG (Körperkarte, Kurve, Balken), Ansichten Krafttraining und Tag, Fuß, Meta-Angaben, 404- und 429-Seite; Prüfung `SharePageTests` (Überschriften, Änderung je Satz, ausgeblendete Inhalte, CSP-Hashes, nur relative Quellen, keine Kennungen)
- [x] 5.2 `SharePageController` mit `/s/{token}` und `/s/og.png`, Policy `SharePage`, Header, 429-Seite im Rate Limiter, Routen-Wächter und Architekturtest; Prüfung `SharePageApiTests` (gültig, 404 byte-gleich für alle Fälle, 429 ab dem 61. Aufruf, Header, Momentaufnahme bleibt nach Änderung), `HealthConsentApiTests`, `EndpointAuthorizationTests`
- [x] 5.3 Logs-und-Traces-Test für gültige, ungültige und begrenzte Aufrufe; Prüfung `SharePageLoggingTests`

## 6. REST

- [x] 6.1 `ShareLinksController` (`POST`, `GET`, `DELETE`), Verträge in `Gainer.Contracts/Sharing`, Policy `ShareLinkCreate`, OpenAPI; Prüfung `ShareLinksApiTests` mit zwei Nutzern (201, 404 fremd und leerer Tag, 400, 409, 429, Admin sieht nichts) und `contracts/openapi/Gainer.Api.json`

## 7. MCP

- [x] 7.1 `GainerShareTools` mit `create_share_link` (Bestätigung), `list_share_links`, `revoke_share_link` (Bestätigung), Registrierung und Schreib-Tool-Liste; Guidance und Skill `fitness-data-principles`; Prüfung `ConnectorFlowTests.ShareLinks.cs` (zwei Nutzer, Bestätigung, ohne Schreibrecht) und `ConnectorFlowTests` (Skill-Tool-Namen)

## 8. Edge und Betrieb

- [x] 8.1 `deploy/Caddyfile`: `handle /s/*` mit `log_skip` und Weiterleitung; RUNBOOK-Hinweis zum Host-Caddy; Prüfung `caddy validate` mit `caddy:2.11.9-alpine` und `caddy adapt` zeigt `log_skip`
- [x] 8.2 Datenschutzerklärung im Caddyfile: Abschnitt „Geteilte Seiten“, Rechtsgrundlagen, Speicherdauer, Empfänger, IP-Adressen; Prüfung Edge-Test der Datenschutzseite (`tests/skills` bzw. bestehender Seitentest) und `caddy validate`

## 9. App

- [x] 9.1 Pigeon `shareUrl(String url)` neben `shareFile`, Swift-Umsetzung mit `UIActivityViewController`; Prüfung `dart format`, `flutter analyze`, CI-Jobs „iOS Simulator build“
- [x] 9.2 API-Modelle und `ShareLinkRepository` (Erstellen, Liste, Beenden, Fehlercodes); Prüfung `share_link_repository_test.dart`
- [x] 9.3 Teilen-Sheet mit Zuständen (Standard, offline, ungesendet, noch nicht beim Server, Laden, erstellt, 409, 429) und Menüeinträgen im Training (nur beendet) und im Ernährungstag; Prüfung `share_link_sheet_test.dart` (Widget-Tests, Textgröße 1,3/1,5/2,0, VoiceOver) und Goldens
- [x] 9.4 Verwaltung „Geteilte Links“ unter Mehr › Daten & Sync (Liste, leer, offline, Wischen, Detail, Bestätigung); Prüfung `share_links_screen_test.dart` und Goldens

## 10. Abschluss

- [x] 10.1 `graphify update .`, Format- und Analyzer-Läufe, betroffene Testordner, `openspec validate --strict`
