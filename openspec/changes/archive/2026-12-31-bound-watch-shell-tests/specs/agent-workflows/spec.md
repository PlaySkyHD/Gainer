# Spec Delta

## ADDED Requirements

### Requirement: Tests der Shell-Gruppe im Watch-Test enden begrenzt
In `apps/mobile/test/ui/training/workout_watch_test.dart` SHALL jeder `testWidgets`-Fall der Gruppe „Beenden von der Uhr mit Shell“ einen Timeout von 2 Minuten haben, damit ein Hänger vor dem Job-Limit mit Testnamen scheitert. Der Tear-down der Gruppe SHALL die Testdaten über `_runWithFrames` schließen, nicht über `tester.runAsync`.

#### Scenario: Offene Transaktion beim Schließen
- **GIVEN** eine Drift-Transaktion aus der Fake-Zeit hält die Sperre und läuft erst nach 200 ms echter Zeit weiter
- **WHEN** der Test „Schließen endet, während eine Transaktion aus der Fake-Zeit die Sperre hält“ endet und der Tear-down die Testdaten schließt
- **THEN** enden Transaktion und Schließen, und der Test besteht; mit `await tester.runAsync(fixture.dispose)` hängt er bis zum Timeout

#### Scenario: Hängender Test wird mit Namen gemeldet
- **GIVEN** ein Test der Gruppe wartet auf etwas, das nie endet
- **WHEN** 2 Minuten vergangen sind
- **THEN** scheitert er mit seinem Testnamen und „Test timed out after 2 minutes“
