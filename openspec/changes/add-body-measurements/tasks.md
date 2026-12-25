## 1. Server

- [x] 1.1 Maße, Grenzen, Mutation und Auswertung mit Fixture `contracts/fixtures/body-measurements.json` (`BodyMeasurementFixtureTests`, `BodyMeasurementTests`)
- [x] 1.2 `BodyMeasurementDay`: Tabelle, Handler, Queries, Migration, Protokoll, Kontolöschung, Export (`BodyMeasurementSyncTests` mit zwei Nutzern, `SyncContractTests`, `AccountDeletionTests`)
- [x] 1.3 MCP: `list_body_measurements`, `save_body_measurements`, `GainerMcpGuidance`, Skills (`ConnectorFlowTests` mit zwei Nutzern, Parität)

## 2. App: Domäne und Sync

- [x] 2.1 Modell, Grenzen und Auswertung mit derselben Fixture (`body_measurement_test.dart`)
- [x] 2.2 Repository mit Teiländerungen, Codec, Protokoll, Zusammenführen, Tagesübernahme und Konfliktnamen (`body_measurement_sync_test.dart`)

## 3. App: Oberfläche

- [x] 3.1 Einstieg „Fortschritt“ und Seite „Körpermaße“ mit Löschen, Zuständen und großer Schrift
- [x] 3.2 Formular „Maße“ mit Datum, Prüfung und Rückfrage beim Schließen
- [x] 3.3 Verlauf je Maß mit Zeitraum und VoiceOver-Text

## 4. Datenschutz und Texte

- [x] 4.1 `/datenschutz`, Einwilligungsbildschirm, README
