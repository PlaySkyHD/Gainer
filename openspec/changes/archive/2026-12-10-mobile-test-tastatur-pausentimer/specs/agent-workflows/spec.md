## ADDED Requirements

### Requirement: Offene Tastatur in Mobile-Tests über testTextInput prüfen
`.agents/instructions/mobile.instructions.md` SHALL im Abschnitt „Prüfen“ direkt nach dem Punkt zum roten Bugfix-Test verlangen, dass ein Test, der eine offen bleibende Tastatur prüft, `tester.testTextInput.isVisible` erwartet und nicht nur `focusNode.hasFocus`. Die Regel SHALL den Grund nennen (ein neu aufgebautes `EditableText` behält den Fokus, schließt aber die Eingabeverbindung) und `_expectKeyboardOpen` in `test/ui/training/set_input_focus_test.dart` als Beispiel nennen.

#### Scenario: Tastaturregel im Abschnitt „Prüfen“
- **GIVEN** `.agents/instructions/mobile.instructions.md`
- **WHEN** `git grep -n 'testTextInput.isVisible' -- .agents/instructions/mobile.instructions.md` läuft
- **THEN** gibt es genau einen Treffer, und er liegt im Abschnitt „Prüfen“ direkt nach dem Punkt „Ein Bugfix-Test schlägt ohne den Fix fehl …“, mit `focusNode.hasFocus`, dem Grund und dem Beispiel `_expectKeyboardOpen`

#### Scenario: Fokus bleibt, Tastatur ist zu
- **GIVEN** ein Agent stellt nach, dass ein Zahlenfeld nach einem Neuaufbau, Pausenstart oder Zuklappen die Tastatur verliert
- **WHEN** er den Widget-Test nach der Mobile-Instruction schreibt
- **THEN** erwartet der Test `tester.testTextInput.isVisible` und wird rot, obwohl `focusNode.hasFocus` true bleibt

### Requirement: Pausentimer in Mobile-Tests nur mit activeWorkoutWithTimers
`.agents/instructions/mobile.instructions.md` SHALL im Abschnitt „Prüfen“ festhalten, dass Pausentimer und „Timer automatisch starten“ im Trainingsscreen-Test nur mit `activeWorkoutWithTimers(harness, fixture)` aus `test/ui/training/rest_timer_test_support.dart` wirken und `ActiveWorkoutController(harness.repository)` keinen `restTimer` hat.

#### Scenario: Timer-Hinweis im Abschnitt „Prüfen“
- **GIVEN** `.agents/instructions/mobile.instructions.md`
- **WHEN** `git grep -n 'activeWorkoutWithTimers' -- .agents/instructions/mobile.instructions.md` läuft
- **THEN** gibt es genau einen Treffer, und er liegt im Abschnitt „Prüfen“ mit `test/ui/training/rest_timer_test_support.dart` und dem Hinweis auf den fehlenden `restTimer` von `ActiveWorkoutController(harness.repository)`

#### Scenario: Nachstellung mit laufender Pause
- **GIVEN** ein Agent stellt einen Fehler nach, der nur bei laufender Pause oder mit „Timer automatisch starten“ auftritt
- **WHEN** er den Trainingsscreen-Test nach der Mobile-Instruction aufbaut
- **THEN** erzeugt er den Controller mit `activeWorkoutWithTimers(harness, fixture)`, die Pause startet im Test, und ein grüner Lauf ohne Timer zählt nicht als Beleg „nicht nachstellbar“
