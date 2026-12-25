## 1. Server

- [ ] 1.1 `RecoveryBaseline` und Fixture `contracts/fixtures/recovery-baseline.json` mit Grenzfällen (`RecoveryBaselineTests`)
- [ ] 1.2 Erholungsbremse, Schlaf aus Apple Health und `training-analysis-v4` mit Fixture `training-analysis.json` (`TrainingAnalysisFixtureTests`)
- [ ] 1.3 `DailyRecoveryDay`: Entität, Mutation, Handler, Queries, Migration, Protokoll, Kontolöschung, Export (`DailyRecoverySyncTests` mit zwei Nutzern)
- [ ] 1.4 Analyse und Übungskontext lesen Erholungswerte (Integrationstest)
- [ ] 1.5 MCP: `get_recovery`, Analysefelder, Beschreibungen, `GainerMcpGuidance`, Skills (`ConnectorFlowTests` mit zwei Nutzern, Parität)

## 2. App: Domäne, Sync und Übernahme

- [ ] 2.1 Modell, Vergleich und Analyse mit denselben Fixtures; differenzieller Vergleich Dart gegen C# mit festem Seed
- [ ] 2.2 Repository, Codec, Protokoll, Zusammenführen und Konflikte (`daily_recovery_sync_test.dart`)
- [ ] 2.3 Health-Typ, Pigeon-Methode und Swift-Leser (Syntax lokal, Build und XCTest im CI-Job `ios-simulator`)
- [ ] 2.4 Import mit Tageszuordnung, HRV im Schlaffenster und Lauf nach der Freigabe (`health_activity_importer_test.dart`)

## 3. App: Oberfläche

- [ ] 3.1 Gruppe „Erholung“ im Check-in-Tab, Zustände und große Schrift
- [ ] 3.2 Übersicht: Kacheln, vergangene Tage, Hinweis „Ruhepuls und HRV auffällig“
- [ ] 3.3 Analyse, Hinweiszeile im Training, Übungsstatistik und Ausblick mit den neuen Eingaben

## 4. Datenschutz und Texte

- [ ] 4.1 `/datenschutz`, `NSHealthShareUsageDescription`, Text „Apple Health verbinden“
