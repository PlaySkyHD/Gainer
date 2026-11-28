# Tasks

## 1. Server

- [x] 1.1 Zuordnung und Prüfung der Änderungen (`ExerciseMuscleCorrectionPlanner`). Prüfung: `ExerciseMuscleCorrectionPlannerTests` grün.
- [x] 1.2 Korrektur über `CustomExerciseMutationHandler.UpdateAsync` mit Änderungserfassung, ein Batch im Änderungsfeed, gemeinsamer `SyncChangeFeedWriter` mit dem Sync-Push. Prüfung: `ExerciseMuscleCorrectionTests`, `SyncBaseVersionAndReplayTests`, `ExerciseCatalogSyncPersistenceTests` in der CI grün.
- [x] 1.3 Befehl `--apply-exercise-muscles` mit Probelauf, Exit-Code und Ausgabe ohne E-Mail. Prüfung: `ExerciseMuscleCorrectionTests` in der CI grün.

## 2. Betrieb

- [x] 2.1 Workflow `admin-exercise-muscles.yml` und Abschnitt im Runbook.

## 3. Spec

- [x] 3.1 `openspec validate --specs --strict` in der CI grün.
