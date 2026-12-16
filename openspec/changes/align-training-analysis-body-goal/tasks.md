## 1. Fixture (zuerst)

- [x] 1.1 `training-analysis.json`: Regeltexte für Körperziel, `Holding`, `Hold`, v3; Eingabe `bodyGoals`; Erwartung `bodyGoal` in allen Fällen; Version v3 in allen Fällen
- [x] 1.2 Neue Fälle: Cut-Stagnation 3 × 8 bei 60 kg, Erhalt dasselbe, Cut-Grenzen −2,49/−2,50/−9,99/−10,00/−10,01 %, Cut mit `FailureOnMostSets` bei −3 %, Cut am oberen Ende (mit und ohne kurze Nacht) und unter dem Bereich, Körpergewicht im Cut, künftiges und beendetes Ziel, Ziel ab heute, Bulk

## 2. Server

- [x] 2.1 Core `TrainingAnalysis.cs`: `TrainingAnalysisOptions`, Zielauflösung, `Holding`, `Hold`, `HoldReason`, Regeln, Texte; `InsightAlgorithms` v3; Fixture-Test grün (`TrainingAnalysisFixtureTests`, `ExerciseContextFixtureTests`)
- [x] 2.2 `TrainingAnalysisQueries.cs`: aktive Ziele in derselben Transaktion lesen und übergeben
- [x] 2.3 MCP: `GainerAnalysisTools.cs` Beschreibung und Felder `BodyGoal`/`HoldReason`, `get_exercise_context` mit `BodyGoal` (`ExerciseContext.cs`, `GainerExerciseTools.cs`); Skills `fitness-data-principles`, `training-plan-builder`, `training-progression-recovery/references/progression-and-periodization.md`
- [x] 2.4 `ConnectorFlowTests`: Nutzer A mit Cut-Ziel (`Cut`, `Holding`, `Hold`), Nutzer B mit beendetem Cut und aktivem Bulk (`Bulk`, `Stagnating`, `ChangeStimulus`), beide auch über `get_exercise_context`, v3 in den bestehenden Fällen

## 3. App

- [x] 3.1 `training_analysis.dart`: dieselben Regeln, `bodyGoals` in `compute`, Fixture-Test grün
- [x] 3.2 Aufrufer: `training_analysis_view_model.dart`, `exercise_statistics_view_model.dart`, `workout_view_model.dart` lesen die Ziele aus `BodyRepository`
- [x] 3.3 UI: Label „Gehalten“, Badge-Farbe, `recommendationLabel` für `Hold`, „Mögliche Ursachen“ ohne `Holding`; `training_suggestion.dart` (`_reason`, Platzhalter)
- [x] 3.4 Tests: `training_suggestion_test.dart` (Hinweis und Platzhalter für `Hold`), Widget-Test für Badge „Gehalten“ ohne Ursachen und große Schrift

## 4. Abschluss

- [x] 4.1 `graphify update .`, `dotnet format` geänderter Dateien, `flutter analyze`, `dart format`, Lints und Komplexität, betroffene Flutter-Tests
