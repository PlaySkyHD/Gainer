## 1. Domäne Server

- [x] 1.1 `NutritionLimits` um die Konstanten gespeicherter Lebensmittel ergänzen; `src/Gainer.Core/Nutrition/SavedFoods.cs` mit Entität, Portion, Barcode, Enums, Entwurf mit Validierung, Snapshot, Mutationen, Handler-Schnittstelle und Ausnahmen anlegen (Test: `SavedFoodsFixtureTests`)
- [x] 1.2 Standardmenge, Snapshot-Regel und `valuesEditedByUser` in `SavedFoodRules` umsetzen (Test: `SavedFoodsFixtureTests`)
- [x] 1.3 Gemeinsame Fixture `contracts/fixtures/saved-foods.json` mit Grenzfällen für Validierung, Rundung auf 0,01, Standardmenge, Snapshot (längste Quelle mit Zusatz genau 64 Zeichen) und `valuesEditedByUser` anlegen (Test: `SavedFoodsFixtureTests`, `saved_foods_fixture_test.dart`)

## 2. Server Persistenz und Sync

- [x] 2.1 `ResourceKind.SavedFood = 18`, `SyncProtocol.SavedFoodsVersion`/`CurrentVersion = 13`, `SyncResourceProtocol.ProtocolThirteen` und Mindestversion setzen (Test: `SyncContractTests`, `SyncPersistenceTests`)
- [x] 2.2 EF-Konfiguration für `saved_foods`, `saved_food_portions`, `saved_food_barcodes` und Migration `AddSavedFoods` (Test: `SavedFoodPersistenceTests`)
- [x] 2.3 `SavedFoodMutationHandler` mit Versionsprüfung, Barcode-Eindeutigkeit unter aktiven, Grenze 1.000, Wiederherstellen, Herkunft unverändert und `valuesEditedByUser` (Test: `SavedFoodPersistenceTests`)
- [x] 2.4 `saveSavedFood`/`archiveSavedFood` im `SyncMutationExecutor`, Fehlerzuordnung im `SyncMutationProcessor` (409 `saved_food_barcode_taken` mit `savedFoodId`/`name`, 409 `saved_food_limit_reached`) (Test: `SavedFoodSyncTests`)
- [x] 2.5 Abfragen `ISavedFoodQueries` (Liste mit Filter und Paging, Lookup per Barcode, Standardmenge) nur für den Nutzer der Sitzung (Test: `SavedFoodPersistenceTests`)
- [x] 2.6 Kontolöschung entfernt Lebensmittel, Portionen und Barcodes; Export enthält sie (Test: `AccountDeletionTests`, Export in `SavedFoodSyncTests`)

## 3. App-Datenschicht

- [x] 3.1 Modell `saved_food.dart` mit Validierung, Kategorien, Standardmenge, Snapshot, `valuesEditedByUser` und Suche (Test: `saved_foods_fixture_test.dart`)
- [x] 3.2 App-Längen für Einträge (Name 200, Marke 160) und Gericht-Bestandteile (Name 200) an den Server angleichen (Test: `nutrition_test.dart`)
- [x] 3.3 Codec (`saved-food`, Operationen, Payload, `normalizeSnapshot`), Drei-Wege-Merge, Konfliktwiederherstellung (`forceableAggregateTypes`, Titel, Servertyp), Coalescing-Schutz bei `status`, Typzuordnung in `sync_repository.dart`, `nativeSyncProtocolVersion = 13` (Test: `nutrition_payload_parity_test.dart`, `three_way_merge_test.dart`, `local_sync_store_coalescing_test.dart`, `saved_food_sync_test.dart`)
- [x] 3.4 `SavedFoodRepository` und Durchreichungen in `NutritionRepository` (`watchSavedFoods`, `listSavedFoods`, `findSavedFoodByBarcode`, `saveSavedFood`, `archiveSavedFood`, `restoreSavedFood`, `defaultAmountFor`, `entryDraftFromSavedFood`) mit lokalen Grenz- und Barcodeprüfungen (Test: `saved_food_repository_test.dart`)
- [x] 3.5 Outbox offline → online, Barcode-Konflikt bleibt erhalten und erzwingbar, Erzwingen eines archivierten sendet wartende Änderungen vorher, Pull eines MCP-Stands erscheint in der Liste (Test: `saved_food_sync_test.dart`)

## 4. MCP

- [x] 4.1 `ConnectorWrites`/`ConnectorWriter` um `SaveSavedFoodAsync`/`ArchiveSavedFoodAsync`; `WriteStatus.AlreadySaved` (Test: `ConnectorFlowTests`)
- [x] 4.2 `list_saved_foods` mit Filtern, Paging, `total` und `defaultAmount` (Test: `ConnectorFlowTests`)
- [x] 4.3 `save_saved_food` (Felder, `fromBarcode`, `fromRecentEntryId`, Ändern/Wiederherstellen mit Token) und `archive_saved_food` mit Token, Protokoll 13 (Test: `ConnectorFlowTests`)
- [x] 4.4 `get_food_by_barcode` mit Vorrang gespeicherter Lebensmittel ohne externen Aufruf, `search_foods` mit `savedMatches`, `log_food` und `save_saved_meal` mit `savedFoodId` (Test: `ConnectorFlowTests`)
- [x] 4.5 Werkzeuglisten in `ConnectorFlowTests`, `GainerMcpGuidance.Instructions`, Skills `fitness-data-principles`, `protein-quality-and-diets`, `nutrition-energy-macros/references/adherence-and-safety.md` (Test: `ConnectorFlowTests`)

## 5. Datenschutz und Abschluss

- [x] 5.1 `/datenschutz` in `deploy/Caddyfile` um eigene und gespeicherte Lebensmittel ergänzen (Test: CI-Schritt mit Caddy und `curl /datenschutz` in `ci.yml`, lokal `caddy validate` bzw. Textprüfung per `grep`)
- [x] 5.2 OpenAPI neu erzeugen, `dotnet format`, `dart format`, `flutter analyze`, Komplexitätsprüfung, betroffene Tests (Test: lokale Läufe, CI)
- [x] 5.3 Protokollnummer vor dem Merge gegen aktuelles `main` prüfen (Test: `SyncContractTests`)
