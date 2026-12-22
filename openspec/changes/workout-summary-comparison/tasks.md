# Tasks

## 1. Vergleich in App und Server

- [x] 1.1 Fixture `contracts/fixtures/training-statistics.json` um Vergleichsfälle und Regeln erweitern: Tabelle aus #1149, Gleichstand, erstes Mal, doppelter Block, nur Aufwärmsätze, gelöscht/laufend/später, gleicher Startzeitpunkt, einseitig fehlendes Körpergewicht, Rundungsgrenze. Prüfung: beide Fixture-Tests zuerst rot.
- [x] 1.2 `summarizeTraining` liefert `comparisons`. Prüfung: `training_statistics_fixture_test.dart`.
- [x] 1.3 `TrainingStatistics.Summarize` liefert `Comparisons`. Prüfung: `TrainingStatisticsFixtureTests`.

## 2. MCP

- [x] 2.1 `get_workout_summary` um `PreviousBest`, `WeightChangeKg`, `RepetitionsChange`, `Trend` erweitern, Tool-Beschreibung und Skill `fitness-data-principles` ergänzen. Prüfung: `ConnectorFlowTests` mit zwei Nutzern und Skill-Tests; Tests der geteilten Momentaufnahme unverändert grün.

## 3. Oberfläche

- [x] 3.1 Karte „Im Vergleich zum letzten Mal“ mit VoiceOver, lbs und großer Schrift. Prüfung: `workout_summary_comparison_test.dart`.
- [x] 3.2 Rekorde je Übung in einer Karte. Prüfung: `workout_summary_comparison_test.dart`.
- [x] 3.3 Karte „NÄCHSTES MAL“ mit Schalter aus `ActiveWorkoutController.restSettings`. Prüfung: `workout_summary_comparison_test.dart` (Schlaf, Schalter, zu wenig Daten, Fehler).
- [ ] 3.4 Golden `workout_summary_light.png` neu. Prüfung: Workflow `goldens.yml` und CI.

## Workflow follow-up

- Change archivieren und `openspec validate --specs --strict` ausführen.
