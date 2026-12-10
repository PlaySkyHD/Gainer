# Proposal

## Why

Beim Refinement von #816 (`rwr-20261209-training-feedback`) blieb die Nachstellung des Fokusverlusts im Wdh.-Feld zweimal grün, obwohl der Fehler bestand: Der Test prüfte nur `focusNode.hasFocus`, und ohne `activeWorkoutWithTimers` startete keine Pause. Ein neu aufgebautes `EditableText` übernimmt denselben `FocusNode`, das alte schließt beim `dispose` die Eingabeverbindung (`EditableTextState.dispose` ruft `_closeInputConnectionIfNeeded`, Flutter 3.47.9); der Fokus bleibt, die Tastatur ist zu. `ActiveWorkoutController` baut den Pausentimer nur über `restTimerFactory`. `.agents/instructions/mobile.instructions.md` nennt beides bisher nicht (#827). #816 hat nur das Testmuster `_expectKeyboardOpen` geliefert, keine Regel.

## What Changes

- `.agents/instructions/mobile.instructions.md`, Abschnitt „Prüfen“: direkt nach dem Punkt „Ein Bugfix-Test schlägt ohne den Fix fehl …“ zwei Punkte ergänzen:
  - Prüft ein Test, dass die Tastatur offen bleibt, erwartet er `tester.testTextInput.isVisible`, nicht nur `focusNode.hasFocus`, mit Grund und Beispiel `_expectKeyboardOpen` in `test/ui/training/set_input_focus_test.dart`.
  - Pausentimer und „Timer automatisch starten“ wirken im Trainingsscreen-Test nur mit `activeWorkoutWithTimers(harness, fixture)` aus `test/ui/training/rest_timer_test_support.dart`; `ActiveWorkoutController(harness.repository)` hat keinen `restTimer`.

Non-Goals: keine Änderung an bestehenden Tests (auch nicht an den Fokusprüfungen mit `hasFocus`), an `ActiveWorkoutController` oder an den Testhilfen; keine Änderung anderer Punkte der Datei (etwa MCP-Connector, #818); keine automatische Prüfung auf fehlende Tastaturprüfungen.

Security-Auswirkungen: keine. Breaking Changes: keine. Keine APIs, Datenmodelle oder Backend-Komponenten betroffen; reine Agent-Anleitung, Querschnitt ohne Zuordnung zur Kernjourney.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: zwei neue Anforderungen an die Mobile-Instructions, Abschnitt „Prüfen“: offene Tastatur über `testTextInput.isVisible` prüfen und Pausentimer im Test nur mit `activeWorkoutWithTimers`.

## Impact

Betroffen ist nur `.agents/instructions/mobile.instructions.md`. Laufzeit, Datenverarbeitung, MCP-Tools, Privacy-Artefakte, Oberfläche und Motion bleiben unverändert.
