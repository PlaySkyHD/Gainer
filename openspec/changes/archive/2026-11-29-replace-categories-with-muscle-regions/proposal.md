# Proposal

## Why

Übungskategorien (Basis- und eigene) werden nicht genutzt und doppeln die Muskelzuordnung: Ob eine Übung „Brust“ oder „Arme“ ist, steht schon in ihren Hauptmuskeln. Die Pflege eigener Kategorien, die Kategorie-Bibliothek, ein eigener Sync-Ressourcentyp und die Kategorie-Zuordnung im Basiskatalog kosten Code und Bedienung, ohne Nutzen. Gainer hat derzeit einen einzigen Nutzer, ein harter Schnitt ist daher vertretbar.

## What Changes

- **BREAKING** Kategorien entfallen ganz: Basis- und eigene Kategorien, Zuordnungen, die Kategorie-Bibliothek in der App, der Kategorie-Filter und die Kategorie-Auswahl im Übungseditor.
- Neu sind sechs feste Körperregionen (Brust, Rücken, Schultern, Arme, Beine, Rumpf). Sie folgen aus den Hauptmuskeln. Eine Übung steht in jeder Region ihrer Hauptmuskeln, ohne Hauptmuskel unter „Ohne Muskelzuordnung“. App (`MuscleRegion`) und Backend (`MuscleRegions`) teilen die Fälle in `contracts/fixtures/muscle-regions.json`.
- Übungsauswahl und Übungsverwaltung gruppieren und filtern nach Region statt nach Kategorie.
- **BREAKING** Sync-Protokoll 5: kein Ressourcentyp `ExerciseCategory`, kein `categoryIds` an eigenen Übungen; `CustomExercise` braucht Protokoll 5. Die App verwirft beim Update lokale Kategorien und wartende Kategorie-Änderungen.
- **BREAKING** REST `GET /exercise-catalog`: ohne `categories` und `categoryIds`.
- Basiskatalog ohne Kategorien (neue Schemaversion der Katalogdatei, gleiche Übungs-IDs).
- MCP `search_exercises`: Filter `region` (auch `none`) und `muscle` statt `categoryId`; jede Übung nennt ihre Regionen, die Antwort listet die Regionen einmal.
- Migration löscht Kategorie-Tabellen, Zuordnungen und Kategorie-Einträge im Änderungsfeed.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `exercise-catalog`: Kategorien entfernt, Körperregionen neu, Auswahl nach Region.
- `training-session`: Übungsauswahl listet Regionen statt Kategorien.
- `ai-connector`: `search_exercises` mit Region- und Muskelfilter.
- `offline-sync`: Protokoll 5 ohne Übungskategorien.

## Impact

Backend: Core (`ExerciseCategory*`, `MuscleRegions`, `SyncResourceProtocol`), Infrastructure (Handler, Queries, Katalog-Snapshot, `exercise-catalog.v2.json`, Migration), API (Controller, MCP, OpenAPI), Contracts (`SyncProtocol.CurrentVersion = 5`). App: Domain-Modell, lokaler Sync-Speicher und Schema, Katalog-Provider, Übungsbibliothek, Übungsauswahl, Übungseditor; `category_library_*` entfällt. Ältere Apps müssen aktualisiert werden, bevor sie wieder Training synchronisieren.
