# Tasks

## 1. Schlüssel

- [x] 1.1 `rotatorCuff` in `MuscleKeys.Known` nach `rearDelts`. Prüfung: `ExerciseCatalogDomainTests` (18 Schlüssel, Position, Validierung).
- [x] 1.2 `Muscle.rotatorCuff` („Rotatorenmanschette“) nach `rearDelts`, Gruppe „Rücken“. Prüfung: `muscle_volume_test.dart`.

## 2. Muskelvolumen und MCP

- [x] 2.1 Fixture `muscle-volume.json` mit 18 Muskeln und Gleichstand Rotatorenmanschette/Bauch. Prüfung: `MuscleVolumeFixtureTests` und `muscle_volume_fixture_test.dart`.
- [x] 2.2 Beschreibung von `get_muscle_volume` nennt 18 Muskeln; `ConnectorFlowTests` erwartet 18 Muskeln mit `rotatorCuff` (CI, Postgres).

## 3. Körperkarte

- [x] 3.1 Fläche auf dem Schulterblatt in der Rückansicht, Treffertest von oben nach unten. Prüfung: Goldens in `test/ui/training`.
- [x] 3.2 Geordnete Ebenenliste je Ansicht, vorberechnete Trefferreihenfolge. Prüfung: `body_map_test.dart` (Schulterblatt, Brust/vordere Schulter, Latissimus/hintere Schulter, hintere Schulter/Trapez).
- [x] 3.3 Szenario „Rotatorenmanschette zuordnen“ im Editor. Prüfung: `muscle_map_test.dart`.

## 4. Unbekannte Schlüssel

- [x] 4.1 `CatalogExercise` behält unbekannte Schlüssel, Editor und Validierung rechnen sie in die Höchstzahlen ein. Prüfung: `muscle_volume_test.dart` (Round-Trip mit `futureMuscle`) und `muscle_map_test.dart` (Speichern im Editor).
- [x] 4.2 KI-Vorschlag mit nur unbekannten Muskeln ohne Formatfehler, Hinweis im Sheet. Prüfung: `api_client_test.dart`, `muscle_ai_test.dart`.

## 5. Spec

- [x] 5.1 `openspec validate add-rotator-cuff-muscle --strict` und nach dem Archivieren `openspec validate --specs --strict` grün.
