## 1. Gemeinsame Regeln

- [x] 1.1 `contracts/fixtures/muscle-regions.json` mit Regionen und Fällen
- [x] 1.2 `MuscleRegions` (C#) und `MuscleRegion` (Dart) mit Fixture-Tests

## 2. Backend

- [x] 2.1 Kategorien aus Core, Infrastructure, API und Contracts entfernen (Mutationen, Handler, Abfragen, Export, Zusammenführen, Muskelkorrektur)
- [x] 2.2 Basiskatalog ohne Kategorien, Snapshot-Validierung angepasst
- [x] 2.3 Migration: Kategorie-Tabellen, Zuordnungen und Feed-Einträge `ExerciseCategory` löschen
- [x] 2.4 Sync-Protokoll 5, `CustomExercise` mit Mindestprotokoll 5
- [x] 2.5 REST-Katalog ohne Kategorien, OpenAPI und `accepted-breaking-changes.json`
- [x] 2.6 MCP `search_exercises` mit Region und Muskel, `ConnectorFlowTests`
- [x] 2.7 Unit- und Integrationstests grün, `dotnet format --verify-no-changes`

## 3. App

- [x] 3.1 Kategorien aus Domain, API-Modellen, Katalog-Provider und Repositories entfernen
- [x] 3.2 Sync-Protokoll 5, lokales Schema ohne Kategorien, wartende Kategorie-Änderungen verwerfen
- [x] 3.3 Übungsbibliothek und Übungsauswahl nach Region, Kategorie-Bibliothek und Editor-Auswahl entfernen
- [x] 3.4 Tests und Goldens angepasst, Textgröße 2 geprüft, `flutter analyze` und Format grün

## 4. Abschluss

- [x] 4.1 `openspec validate replace-categories-with-muscle-regions --strict`
- [x] 4.2 Archivieren und `openspec validate --specs --strict`
