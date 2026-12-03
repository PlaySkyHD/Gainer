# Tasks

## 1. Gemeinsame Fixture

- [ ] 1.1 `contracts/fixtures/training-schedule.json` um Reihenfolge-Fälle erweitern (Ablauf A→B→C mit anderem Plan, Überspringen/Festlegen und Ablösung, archivierter Plan, freies Training, lange Pause, Wochenziel mit Wochengrenze und zwei Trainings an einem Tag, Tagesart ohne Planung); neue Felder `nextInSequence` und `weekProgress` – geprüft durch die Fixture-Tests in 2.4 und 5.2

## 2. Core und Persistenz (C#)

- [ ] 2.1 `TrainingScheduleMode.Sequence`, Wire-Wert `sequence`, Felder `NextPlanId`, `NextSetAtUtc`, `WeeklyGoal` an Entity, `TrainingScheduleValues`, `TrainingScheduleSnapshot` und Sync-Request – geprüft durch `MutationContractTests`/`SyncContractTests`
- [ ] 2.2 `TrainingScheduleValidation.ValidateSequence` (1–28 eindeutige Pläne, kein Anker, keine Shifts/Exceptions, `NextPlanId` in Liste und mit `NextSetAtUtc`, Ziel 1–7; Felder leer in anderen Modi) – `TrainingScheduleValidationTests`
- [ ] 2.3 Projektion: `sequence` plant keinen Tag; `NextInSequence()`, `WeekProgress()` – `TrainingScheduleFixtureTests`
- [ ] 2.4 Fixture-Test liest die neuen Felder und prüft `nextInSequence`/`weekProgress` – `dotnet test` UnitTests grün
- [ ] 2.5 EF-Konfiguration, Migration mit Checks, Handler speichert Felder und prüft Eigentum von `NextPlanId` – `TrainingScheduleApiTests`, `PostgreSqlMigrationTests`
- [ ] 2.6 `TrainingScheduleQueries.ProjectionAsync` lädt bei `sequence` das jüngste maßgebliche Training und die Trainings der laufenden Woche – Integrationstest mit Training älter als das Fenster
- [ ] 2.7 Sync-Protokoll 11 (`SyncResourceProtocol`, `SyncProtocol`-Konstanten, `TrainingSchedule` → 11) – Protokoll-/Feed-Tests

## 3. MCP

- [ ] 3.1 `save_training_schedule` mit `sequence`, `nextPlanId`, `weeklyGoal`; Rhythmus-Schreiben verlangt Protokoll 11 – `ConnectorFlowTests`
- [ ] 3.2 `get_training_schedule`/`get_training_today` liefern Reihenfolge, `nextPlan`, `weeklyGoal`, `weekProgress` – `ConnectorFlowTests.Training`
- [ ] 3.3 `shift_training_schedule`/`reschedule_workout` lehnen `sequence` ab – `ConnectorFlowTests`
- [ ] 3.4 Skill `training-plan-builder` schlägt ohne feste Tage die Reihenfolge vor – Text geprüft, Skill-Tests grün

## 4. App-Daten (Dart)

- [ ] 4.1 `TrainingScheduleMode.sequence`, Felder in Modell/JSON, `validateScheduleSlots` für Reihenfolge – `training_schedule_test.dart`
- [ ] 4.2 Codec (`sync_payload_codec.dart`) und Drei-Wege-Merge für die neuen Felder; `nativeSyncProtocolVersion = 11` – `training_sync_codec_test.dart`, `three_way_merge_training_test.dart`
- [ ] 4.3 Projektion: `sequence` ohne Tagesplanung, `nextInSequence`, `weekProgress`, Aktionen Überspringen/Festlegen – `training_schedule_fixture_test.dart`
- [ ] 4.4 Repository: Rhythmus speichern mit Reihenfolge, Aktionen schreiben `nextPlanId`/`nextSetAt` – `training_schedule_repository_test.dart`

## 5. App-UI (Flutter)

- [ ] 5.1 Rhythmus-Editor: Segment „Reihenfolge“, Planliste mit Hinzufügen/Entfernen/Umsortieren (auch VoiceOver), „Als Nächstes“, Wochenziel – Widget-Test
- [ ] 5.2 Heute-Karte Trainings-Tab und Übersicht-Panel mit den Zuständen der Reihenfolge und Wochenfortschritt – Widget-Tests
- [ ] 5.3 Tagesaktionen: Überspringen, Untermenü „Als Nächstes festlegen“, keine Datumsaktionen – Widget-Test
- [ ] 5.4 Kalender ohne Geplant/Verpasst in der Reihenfolge – `calendar_view_model_test.dart`

## 6. Abschluss

- [ ] 6.1 `dotnet format`, `dotnet build`, betroffene .NET-Tests; `dart format`, `flutter analyze`, betroffene Flutter-Tests; `graphify update .`
- [ ] 6.2 Tagesart in der Reihenfolge in App (`day_target_test.dart`) und Server (Nutrition-MCP) geprüft

## Workflow follow-up

- Archivierung und PR übernimmt pr-delivery.
