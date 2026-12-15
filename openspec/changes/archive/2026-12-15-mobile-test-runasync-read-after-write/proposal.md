# Proposal

## Why

Das Refinement von #1034 schrieb vor, nach dem Beenden über `tester.runAsync(fixture.account.training.readActiveWorkout)` zu lesen, weil `runAsync` „nur den Datenbank-Lesezugriff“ erhalte. Nachgestellt hing der Test damit zweimal bis zum Test-Timeout von 10 Minuten; über `_runWithFrames` war derselbe Aufbau grün (#1062). Ursache: `.agents/instructions/mobile.instructions.md`, Abschnitt „Prüfen“, beschreibt bei `tester.runAsync(f)` nur die Richtung „`f` wartet auf Arbeit aus der Fake-Uhr“. Die Gegenrichtung fehlt: Hält eine Schreiboperation aus der Fake-Zeit (etwa das Speichern nach einem Tap) schon die Sperre von Drift, wartet auch ein reines Lesen in `runAsync` in echter Zeit dahinter, und ohne `pump` läuft die Schreiboperation nicht weiter.

## What Changes

- `mobile.instructions.md`, Abschnitt „Prüfen“: neuer letzter Unterpunkt unter dem Punkt zu `tester.runAsync(f)`. Er hält fest, dass auch ein reines Lesen in `tester.runAsync` hängt, wenn nach einer Aktion noch eine Schreiboperation aus der Fake-Zeit die Sperre von Drift hält, und verlangt für ein solches Lesen die begrenzte Schleife, Beispiel `_untilNoActiveWorkout` in `test/ui/training/workout_watch_test.dart` (#1034).
- Der Unterpunkt steht nach den bestehenden Unterpunkten und nennt den Helfer `_runWithFrames` nicht wörtlich, damit die Szenarien „Unterpunkte unter der Regel“ und „Regel im Abschnitt „Prüfen““ weiter gelten.

Non-Goals: keine Änderung an Tests oder App-Code; keine Massenumstellung bestehender Tests, die nach `settle` über `runAsync` lesen (kein Flake-Beleg).

Security-Auswirkungen: keine. Breaking Changes: keine.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Reines Lesen nach Schreiben aus der Fake-Zeit“. Eine MODIFIED-Fassung von „Begrenzte Schleife statt runAsync bei Arbeit in Fake-Zeit“ würde über 500 Zeichen wachsen.

## Impact

Betroffen ist nur `.agents/instructions/mobile.instructions.md`. Laufzeit, Datenverarbeitung, MCP-Tools, Privacy-Artefakte, Oberfläche und Motion bleiben unverändert.
