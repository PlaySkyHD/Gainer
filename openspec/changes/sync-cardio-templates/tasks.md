## 1. Domäne und gemeinsame Testvektoren

- [x] 1.1 Gemeinsame Fixture `contracts/fixtures/cardio-templates.json` mit gültigen und ungültigen Vorlagen an allen Grenzen (Name 100/101, Phasenname 60/61, Dauer 29/30/3600/3601 s, 30/31 Phasen, Summe 14 400/14 401 s, Zone 0/1/5/6, bpm 39/40 und 230/231, `lowBpm ≥ highBpm`, unbekannter Zieltyp), Normalisierung (Name getrimmt, auch BOM und Unicode-Leerzeichen wie Darts `String.trim`) und Inhaltsgleichheit (Test: `CardioTemplatesFixtureTests`, `cardio_templates_fixture_test.dart`)
- [x] 1.2 `src/Gainer.Core/Training/CardioTemplates.cs`: Entität, Phase, Ziel, Entwurf mit Validierung, Snapshot, Mutationen, Handler- und Abfrage-Schnittstellen, Ausnahmen, mitgelieferte Vorlagen (Test: `CardioTemplatesFixtureTests`)
- [x] 1.3 App-Modell `cardio_template.dart` um Sync-JSON (`templateId`, Version, Zeitstempel), Normalisierung und Inhaltsgleichheit erweitern (Test: `cardio_templates_fixture_test.dart`)

## 2. Server Persistenz und Sync

- [x] 2.1 `ResourceKind.CardioTemplate = 19`, `SyncProtocol.CardioTemplatesVersion`/`CurrentVersion = 19`, `SyncResourceProtocol.ProtocolNineteen` und Mindestversion (Test: `SyncContractTests`, `SyncPersistenceTests`, `CardioTemplateSyncTests`)
- [x] 2.2 EF-Konfiguration `cardio_templates` (Phasen `jsonb`) und Migration `AddCardioTemplates` (Test: `CardioTemplateSyncTests`)
- [x] 2.3 `CardioTemplateMutationHandler` mit Versionsprüfung, Grenze 50, Löschen mit Tombstone, Wiederholung idempotent, fremde ID nicht gefunden (Test: `CardioTemplateSyncTests`)
- [x] 2.4 Fälle `saveCardioTemplate`/`deleteCardioTemplate` in `SyncMutationExecutor`, Fehlerzuordnung in `SyncMutationProcessor`/`SyncMutationsController` (422 `validation_failed`, `stale_base_version`, `resource_not_found`) und Payload im Änderungsfeed (Test: `CardioTemplateSyncTests`)
- [x] 2.5 Abfragen `ICardioTemplateQueries` in der Reihenfolge `createdAtUtc`, Name, ID nur für den Nutzer der Sitzung (Test: `CardioTemplateSyncTests`)
- [x] 2.6 Kontolöschung entfernt Vorlagen; Export enthält sie über den Änderungsfeed (Test: `AccountDeletionTests`, `CardioTemplateSyncTests`)

## 3. App-Datenschicht

- [x] 3.1 Codec (`cardio-template`, Operationen, Payload, ID-Schlüssel), Drei-Wege-Merge, Konfliktwiederherstellung (`forceableAggregateTypes`, Servertyp), Typzuordnung in `sync_repository.dart`, `nativeSyncProtocolVersion = 19`; Konflikte bei beidseitig geändertem Namen und bei fremdem Löschen gegen eigene Änderung (Test: `cardio_template_sync_test.dart`, `three_way_merge_test.dart`, `cardio_templates_fixture_test.dart`)
- [x] 3.2 `CardioTemplateRepository` (eigene Vorlagen, alle mit mitgelieferten, Suche per ID, Speichern, Löschen, Grenze, Neuladen) auf `LocalSyncStore` (Test: `cardio_template_repository_test.dart`, `cardio_template_controller_test.dart`)
- [x] 3.3 `CardioPreferenceValues` ohne Vorlagen, `write` erhält den Schlüssel `templates` bis zur Übernahme, gemeinsame Warteschlange (Test: `cardio_preferences_test.dart`)
- [x] 3.4 Übernahme `CardioTemplateRepository.migrateDeviceTemplates` mit Marker, Inhaltsgleichheit, Umschreiben von `lastTemplateId`, Abbruch und neuem Lauf, Kontowechsel, Zuordnung alt → neu für einen vorher geöffneten Editor; Auslöser nach vollständigem Pull in `MobileAuthController`, auch ohne Schreibrecht (Test: `cardio_template_migration_test.dart`, `cardio_template_sync_test.dart`)

## 4. App-Oberfläche

- [x] 4.1 Vorlagenliste, Editor, Startblatt, Angebotskarte, Einstellungen und Session-Controller lesen und schreiben über das Repository; neue Vorlagen erhalten eine GUID (Test: `cardio_template_ui_test.dart`, `cardio_feedback_test.dart`, `cardio_template_controller_test.dart`, Goldens unverändert)
- [x] 4.2 Liste lädt beim Öffnen und nach jedem Sync neu (Test: `cardio_template_ui_test.dart`)

## 5. MCP

- [x] 5.1 `ConnectorWrites`/`ConnectorWriter` um Speichern und Löschen von Vorlagen (Test: `ConnectorFlowTests.CardioTemplates`)
- [x] 5.2 `list_cardio_templates` mit mitgelieferten und eigenen Vorlagen, `ownCount`, `maxOwn`, `zonesAvailable` (Test: `ConnectorFlowTests.CardioTemplates`)
- [x] 5.3 `save_cardio_template` (Anlegen ohne Rückfrage mit Wiederholungsschutz, die Grenze 50 erst im wiederholungsgeschützten Aufruf, Ändern mit Token) und `delete_cardio_template` mit Token, Protokoll 19, mitgelieferte und fremde IDs abgelehnt (Test: `ConnectorFlowTests.CardioTemplates`)
- [x] 5.4 Parität `ResourceKind.CardioTemplate` in `ConnectorFlowTests.Parity`, Werkzeuglisten, `GainerMcpGuidance.Instructions`, Skill `fitness-data-principles` (Test: `ConnectorFlowTests`)

## 6. Abschluss

- [x] 6.1 OpenAPI bei Bedarf neu erzeugen, `dotnet format`, `dart format`, `flutter analyze`, Komplexitätsprüfung, betroffene Tests (Test: lokale Läufe, CI)
- [x] 6.2 Protokollnummer und Migration vor dem Merge gegen aktuelles `main` prüfen (Test: `SyncContractTests`)
