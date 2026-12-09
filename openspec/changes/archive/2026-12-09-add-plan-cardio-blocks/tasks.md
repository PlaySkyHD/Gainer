# Tasks

## 1. Backend

- [x] 1.1 `CardioBlocks.cs` (Lage, Art, Grenzen, Parser), Entitäten `TrainingPlanCardioBlock` und `WorkoutCardioBlock`, Werte in `TrainingPlanValues` und `WorkoutValues`, Snapshots, Validierung. Prüfung: Unit-Tests der Validierung.
- [x] 1.2 `AppDbContext`, Migration `AddCardioBlocks`, Kontolöschung, `dotnet format`. Prüfung: Migration im Integrationstest.
- [x] 1.3 Plan- und Workout-Handler (null unverändert, leere Liste löscht, Liste ersetzt, Löschen zuerst), Plan-Queries und Workout-Snapshots. Prüfung: Integrationstests gegen PostgreSQL inkl. Payload ohne Feld und Umordnen.
- [x] 1.4 Regel „erledigt“ in Core mit Fixture `contracts/fixtures/cardio-block-completion.v1.json`. Prüfung: Unit-Test gegen die Fixture.
- [x] 1.5 MCP: `get_training_plan`/`list_training_plans`, `save_training_plan` mit `cardioBlocks`, `get_workout` mit Erledigt-Status, Skills. Prüfung: `ConnectorFlowTests` mit zwei Nutzern.

## 2. App

- [x] 2.1 Modelle `PlanCardioBlock`/`WorkoutCardioBlock`, Plan und Training, Validierung, Codec, Dreiwege-Merge, Start aus Plan, Duplizieren, Als Plan speichern, Regel „erledigt“ gegen die Fixture. Prüfung: Modell-, Codec-, Merge- und Fixture-Tests.
- [x] 2.2 Planeditor: Abschnitt „Cardio“ und Block-Sheet. Prüfung: Widget-Test inkl. Textgröße 2 und 1,3.
- [x] 2.3 Trainingsscreen: Karten „Cardio vorher“/„Cardio danach“ mit Haken und automatischem Erledigt. Prüfung: Widget-Test inkl. Textgröße 2 und 1,3.

## 3. Spec

- [x] 3.1 `openspec validate add-plan-cardio-blocks --strict`, im selben PR archivieren, danach `openspec validate --specs --strict`.
