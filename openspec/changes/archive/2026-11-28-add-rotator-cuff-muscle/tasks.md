# Tasks

## 1. Schlüssel

- [x] 1.1 `rotatorCuff` in `MuscleKeys.Known` nach `rearDelts`. Prüfung: `ExerciseCatalogDomainTests` (18 Schlüssel, Position, Validierung).
- [x] 1.2 `Muscle.rotatorCuff` („Rotatorenmanschette“) nach `rearDelts`, Gruppe „Rücken“. Prüfung: `muscle_volume_test.dart`.

## 2. Muskelvolumen und MCP

- [x] 2.1 Fixture `muscle-volume.json` mit 18 Muskeln und Gleichstand Rotatorenmanschette/Bauch. Prüfung: `MuscleVolumeFixtureTests` und `muscle_volume_fixture_test.dart`.
- [x] 2.2 Beschreibung von `get_muscle_volume` nennt 18 Muskeln; `ConnectorFlowTests` erwartet 18 Muskeln mit `rotatorCuff` (CI, Postgres).

## 3. Körperkarte

- [x] 3.1 Fläche auf dem Schulterblatt in der Rückansicht, Treffertest von oben nach unten. Prüfung: Goldens in `test/ui/training`.

## 4. Spec

- [x] 4.1 `openspec validate add-rotator-cuff-muscle --strict` und nach dem Archivieren `openspec validate --specs --strict` grün.
