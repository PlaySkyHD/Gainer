# Tasks

## 1. Nächstes Training nach langer Pause

- [x] 1.1 `contracts/fixtures/training-schedule.json` um eine Pause über 60 Tage und die Grenze 60/61 ergänzen, Regeltext anpassen; Rot in `TrainingScheduleFixtureTests` und `training_schedule_fixture_test.dart` zeigen.
- [x] 1.2 Suche in Dart und C# ändern, Beschreibung von `get_training_today` anpassen. Prüfung: beide Fixture-Tests grün, differenzieller Vergleich Dart/C# ohne Abweichung.

## 2. Kontext-Sheet der Reihenfolge

- [x] 2.1 `showSequenceActions` an das Menü angleichen und die gewählte Pausenaktion durchreichen. Prüfung: Widget-Tests in `training_sequence_test.dart` und `training_break_test.dart`, vorher rot.

## 3. MCP

- [x] 3.1 `reschedule_workout` lehnt Status `OnBreak` mit der Pause als Grund ab, `Restore` bleibt möglich. Prüfung: `ConnectorFlowTests.Breaks.cs`, vorher rot.
- [x] 3.2 `save_training_break` kürzt vorhandene Pausen ohne 366-Tage-Grenzen, Parameterbeschreibungen angepasst. Prüfung: `ConnectorFlowTests.Breaks.cs` mit zwei Nutzern, vorher rot.

## 4. Abschluss

- [x] 4.1 Protokollangaben des Rhythmus in den Deltas. Prüfung: `openspec validate training-break-edge-cases --strict`.
- [x] 4.2 Format, Analyzer und betroffene Tests in Flutter und .NET grün.
