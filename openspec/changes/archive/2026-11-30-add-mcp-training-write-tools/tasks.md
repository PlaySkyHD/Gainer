# Tasks

## 1. Sync

- [x] 1.1 Protokoll 7 in `SyncProtocol` (`CurrentVersion`, `TrainingMergeVersion`), `SyncResourceProtocol` (`ProtocolSeven`) und `nativeSyncProtocolVersion`; kein neuer Ressourcentyp. Prüfung: `SyncContractTests`, Sync-Integrationstests grün.
- [x] 1.2 App: Merge-Regeln für `training-plan` (Einträge je `entryId`, Archiv-Wächter), `workout` (Übungen je `workoutExerciseId`, Sätze als ein Wert), `training-schedule` (Listen als ein Wert, neuer Rhythmus gegen Verschiebung oder Ausnahme ist ein Konflikt) und `custom-exercise` (Archiv-Wächter), Normalisierung mit Prüfung des Domänenmodells. Prüfung: Unit-Tests je Typ, Sync-Test „fremde Planänderung und eigener Name ohne Konflikt“.

## 2. Server

- [x] 2.1 `IConnectorWriter` mit Mindestprotokoll; Trainings-Handler in `IConnectorWriteSession` mit Wächter für das laufende Training (Anlegen, Ändern, Löschen, Zusammenführen).
- [x] 2.2 `ITrainingScheduleQueries.GetStoredAsync`, `ProjectionAsync` in laufender Transaktion, `IExerciseCatalogQueries.LookupAsync`.
- [x] 2.3 Tools `save_training_plan`, `archive_training_plan`, `reorder_training_plans`.
- [x] 2.4 Tools `save_training_schedule`, `reschedule_workout`, `shift_training_schedule`, `delete_training_schedule`.
- [x] 2.5 Tools `log_workout`, `update_workout`, `delete_workout`.
- [x] 2.6 Tools `save_exercise`, `archive_exercise`, `merge_exercises`.
- [x] 2.7 `entryId` in Plänen, `workoutExerciseId` und `supersetId` in `get_workout`; Server-Anweisungen und Skill `fitness-data-principles`.

## 3. Tests und Abschluss

- [x] 3.1 `ConnectorFlowTests` mit zwei Nutzern: jedes neue Tool, fremde Pläne, Trainings und Übungen ohne Namen im Fehler, laufendes Training, Bestätigung in zwei Schritten, Deduplizierung, Protokoll 6 schreibt Ernährung, aber kein Training.
- [x] 3.2 `dotnet format`, Unit-, Architektur-, Sync- und Trainings-Integrationstests; `flutter analyze`, `dart format`, `test/data/sync`.
- [x] 3.3 `openspec validate add-mcp-training-write-tools --strict`, archivieren, `openspec validate --specs --strict`.
