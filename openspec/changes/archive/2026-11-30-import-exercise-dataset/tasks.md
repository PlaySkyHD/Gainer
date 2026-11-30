# Tasks

## 1. Katalog

- [x] 1.1 Dataset-Übungen übersetzen, Muskeln, Typ und Körpergewichtsanteil zuordnen, Duplikate und bestehende Basisübungen zusammenführen. Prüfung: jede Übung hat 1–3 bekannte Hauptmuskeln, höchstens 6 Hilfsmuskeln, eindeutigen Namen.
- [x] 1.2 `exercise-catalog.v3.json` auf `2026.12.1`, `EXERCISE-CATALOG-NOTICE.md` mit Quelle, Revision, Lizenz und Entscheidung.
- [x] 1.3 Migration `ImportExerciseDataset` erzeugen und formatieren. Prüfung: `dotnet format --verify-no-changes`.

## 2. Tests

- [x] 2.1 `ExerciseCatalogSnapshotTests`: Anzahl der Butterfly-Korrektur fest auf den damaligen Stand, neuer Test für Dataset-Einträge, eindeutige Namen und erhaltene IDs. Tests, die die erste Katalogseite oder die ersten 20 Alternativen nach Namen lasen (`ExerciseCatalogSyncPersistenceTests`, `ConnectorFlowTests`), finden ihre Testübungen, weil eigene Übungen in Suche und Alternativen jetzt vor Katalogübungen stehen; neuer Fixture-Fall `eigene-vor-katalog`, App-Test für erneutes Lesen bei geändertem Bestand. Prüfung: Integrationstests zu Katalog und Connector grün.

## 3. Spec

- [x] 3.1 `openspec validate import-exercise-dataset --strict`, nach dem Archivieren `openspec validate --specs --strict` grün.
