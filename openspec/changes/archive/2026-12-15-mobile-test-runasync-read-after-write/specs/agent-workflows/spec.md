## ADDED Requirements

### Requirement: Reines Lesen nach Schreiben aus der Fake-Zeit
`.agents/instructions/mobile.instructions.md` SHALL im Abschnitt „Prüfen“ unter der Regel zur begrenzten Schleife festhalten, dass auch ein reines Lesen in `tester.runAsync` hängt, wenn eine Schreiboperation aus der Fake-Zeit die Sperre von Drift hält, und ein solches Lesen über die begrenzte Schleife verlangen, mit dem Beispiel `_untilNoActiveWorkout` aus `test/ui/training/workout_watch_test.dart`.

#### Scenario: Unterpunkt zum reinen Lesen
- **GIVEN** `.agents/instructions/mobile.instructions.md`
- **WHEN** `git grep -n '_untilNoActiveWorkout' -- .agents/instructions/mobile.instructions.md` läuft
- **THEN** gibt es genau einen Treffer, als letzten Unterpunkt unter dem Punkt mit `_runWithFrames` im Abschnitt „Prüfen“; er nennt reines Lesen, `tester.runAsync`, Schreiboperation aus der Fake-Zeit und die Sperre von Drift

#### Scenario: Lesen nach einer speichernden Aktion
- **GIVEN** ein Widget-Test liest nach einem Tap, dessen Speichern aus der Fake-Zeit noch laufen kann, über ein Repository mit Drift
- **WHEN** er die Mobile-Instructions befolgt
- **THEN** liest er über die begrenzte Schleife mit `pump()` statt über `await tester.runAsync(…)`, und der Test hängt nicht bis zum Test-Timeout
