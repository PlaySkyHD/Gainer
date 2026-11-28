# Tasks

## 1. Berechnungen mit Fixtures

- [x] 1.1 `ExerciseAlternatives` in C# und Dart, Fixture `exercise-alternatives.json` (Gleichstände, archivierte und muskelfremde Übungen, Muskel in beiden Listen, Limit, ohne Hauptmuskel). Prüfung: `ExerciseContextFixtureTests` und `exercise_context_fixture_test.dart`.
- [x] 1.2 Gründe und Alternativen in `TrainingAnalysis`, neuer Fall `ursachen-und-alternativen` in `training-analysis.json` (jede Art von Grund). Prüfung: `TrainingAnalysisFixtureTests` und `training_analysis_fixture_test.dart`.
- [x] 1.3 `ExerciseContext` in C# und Dart, Fixture `exercise-context.json`. Prüfung: `ExerciseContextFixtureTests` und `exercise_context_fixture_test.dart`.

## 2. Abfrage und Tools

- [x] 2.1 `ITrainingAnalysisQueries.ExerciseContextAsync` und `ExerciseAlternativesAsync` in RepeatableRead-Transaktion, Katalog in `AnalysisAsync`. Prüfung: `ConnectorFlowTests.AssistantReadsExerciseContextAndAlternativesOfItsOwnerOnly` (CI, Postgres).
- [x] 2.2 Tools `get_exercise_context` und `get_exercise_alternatives` in `GainerExerciseTools`, `get_training_analysis` mit Gründen und Alternativen. Prüfung: derselbe Integrationstest (Tool-Liste, zwei Nutzer, Name, fremde Übung, Grenzen) und `AssistantReadsTrainingAnalysisOfItsOwnerOnly`.

## 3. App

- [x] 3.1 Tab „Kontext“ in der Übungsstatistik, Ursachen und Alternativen im Detail der Trainingsanalyse. Prüfung: `exercise_context_test.dart` (Inhalt, Alternative öffnen, unbekannte Übung, Analyse-Detail, Textgröße 1,3 und 2,0) und `exercise_context_golden_test.dart`.

## 4. Spec

- [x] 4.1 `openspec validate add-exercise-context --strict` und nach dem Archivieren `openspec validate --specs --strict` grün.
