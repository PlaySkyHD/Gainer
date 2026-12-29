## 1. Server

- [x] 1.1 Ziel in Modell, Prüfung, Migration, Mutation („fehlt“ behält) und Snapshot (`WorkoutDomainTests`, `TrainingPlanPersistenceTests` mit zwei Nutzern)
- [x] 1.2 Rechenregel v5 mit Fixture-Fällen aus dem Prüfplan (`TrainingAnalysisFixtureTests`)
- [x] 1.3 Plan in den Abfragen der Analyse und des Kontexts (`ConnectorFlowTests`)

## 2. App: Domäne und Sync

- [x] 2.1 Modell, Prüfung, Codec, Merge, Duplizieren und Überschreiben (`plan_repetition_target_sync_test.dart`, `workout_validation_test.dart`)
- [x] 2.2 Rechenregel v5 mit derselben Fixture (`training_analysis_fixture_test.dart`) und differenzieller Vergleich gegen C# mit festem Seed

## 3. App: Oberfläche

- [x] 3.1 Sheet und Planeditor (Widget-Tests für Schalter, Grenzen, Verwerfen und Textgröße 2; Golden)
- [x] 3.2 Laufendes Training mit Ziel und Vorschlag (ViewModel- und Widget-Test; Golden)
- [x] 3.3 Zusammenfassung, „Heute wichtig“, Trainingsanalyse und Kontext (Tests der ViewModels)

## 4. MCP

- [x] 4.1 `save_training_plan`, `get_training_plan`, `get_training_analysis`, `get_exercise_context` (`ConnectorFlowTests` mit zwei Nutzern)
- [x] 4.2 Skills zu Plan, Programm und Progression (`ConnectorFlowTests`, Suche nach alten Aussagen)
