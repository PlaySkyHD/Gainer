# Proposal

## Why

`apps/mobile/test/ui/training/workout_watch_test.dart`, Test „offener Screen mit Fehlwerten: die Rückfrage bleibt stehen und beendet“, scheiterte sporadisch in der CI (#1034): Run 49290950448, Job 151658057068, „Mobile / Flutter tests (shard 4 of 4)“, Zeile 151 mit `Expected: null, Actual: <Instance of 'Workout'>`. Der PR änderte nichts unter `apps/`, der Rerun war grün.

Nach `tap('Ohne Werte beenden')` wartete der Test nur ein `settle` aus `training_test_support.dart` ab: sechs Echtzeit-Fenster von 10 ms aus `runAsync` mit `pump`, dann `pumpAndSettle`. Das Beenden in `WorkoutScreen._finishOnce` schreibt über `requestFinish` in Drift und kommt nur in diesen Fenstern weiter. Reichen sie auf einem langsamen Runner nicht, liest `readActiveWorkout` noch das aktive Training. Anders als bei #917 hängt nichts; die Wartezeit ist zu kurz.

## What Changes

- `workout_watch_test.dart`: Ein lokaler Helfer `_untilNoActiveWorkout` ersetzt das einzelne `settle` vor der Prüfung. Er ruft höchstens 50-mal `settle` auf, liest danach über den vorhandenen Helfer `_runWithFrames` und bricht ab, sobald kein aktives Training mehr da ist. Der Test prüft danach `isNull` mit Grund.
- Abweichung vom Refinement: Das Issue sah das Lesen in `tester.runAsync` vor. Nachgestellt hängt dieses Lesen bis zum Test-Timeout von 10 Minuten, sobald das Speichern aus der Fake-Zeit die Sperre von Drift schon hält (wie #917); das betrifft auch die bisherige Form. `_runWithFrames` liest in der Fake-Zeit hinter dem Speichern, pumpt Frames und ist begrenzt. Das folgt der Anforderung „Begrenzte Schleife statt runAsync bei Arbeit in Fake-Zeit“.

Non-Goals: keine Änderung an `settle` in `training_test_support.dart` (ein längerer fester Delay verlangsamt alle Tests und bleibt eine Wette auf die Runner-Geschwindigkeit), an anderen Testdateien oder an Produktcode. Keine allgemeine Regel in `mobile.instructions.md` ohne zweiten Beleg.

Security-Auswirkungen: keine. Breaking Changes: keine.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Speichern nach dem Beenden im Watch-Test begrenzt abwarten“. Die Regeln zur Teststabilität dieser Datei stehen dort schon (#917). Die bestehende Anforderung „Begrenzte Schleife statt runAsync bei Arbeit in Fake-Zeit“ bleibt unverändert; die neue Schleife folgt ihr.

## Impact

Betroffen ist nur `apps/mobile/test/ui/training/workout_watch_test.dart`. Laufzeit, Datenverarbeitung, MCP-Tools, Privacy-Artefakte, Oberfläche und Motion bleiben unverändert. Das Verhalten „Beenden von der Uhr“ in `cardio` bleibt gleich.
