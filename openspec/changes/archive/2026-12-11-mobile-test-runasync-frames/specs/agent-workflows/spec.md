## ADDED Requirements

### Requirement: Begrenzte Schleife statt runAsync bei Arbeit in Fake-Zeit
Die Mobile-Instructions SHALL in „Prüfen“ festhalten, dass `tester.runAsync(f)` keine Frames pumpt und bis zum Test-Timeout hängt, wenn `f` auf Fake-Zeit-Arbeit wartet, die einen Fake-Timer braucht oder zwischendurch in echter Zeit weiterläuft. Abhilfe SHALL eine begrenzte Schleife aus `runAsync` und `pump()` sein, Beispiele `_settleLogout` und `_runWithFrames`. `workout_watch_test.dart` SHALL `settle`, `drainCommands` und `dispose` des Koordinators nur über `_runWithFrames` aufrufen.

#### Scenario: Regel im Abschnitt „Prüfen“
- **GIVEN** `.agents/instructions/mobile.instructions.md`
- **WHEN** `git grep -n '_runWithFrames' -- .agents/instructions/mobile.instructions.md` läuft
- **THEN** gibt es genau einen Treffer im Abschnitt „Prüfen“. Er nennt `tester.runAsync(f)`, Fake-Timer und Fortsetzung in echter Zeit, die begrenzte Schleife mit `pump()`, `_settleLogout` mit `MobileAuthController.logout()` und `MobileAuthState.signedOut` sowie `test/ui/training/workout_watch_test.dart`.

#### Scenario: Koordinator im Watch-Test nur über den Helfer
- **GIVEN** `apps/mobile/test/ui/training/workout_watch_test.dart`
- **WHEN** `git grep -n -E 'coordinator\.(settle|drainCommands|dispose)' -- apps/mobile/test/ui/training/workout_watch_test.dart` läuft
- **THEN** steht jeder Treffer als Argument eines `_runWithFrames`-Aufrufs, und kein `tester.runAsync` erhält den Koordinator

#### Scenario: Gehaltene Datenbanksperre beim ersten Abgleich
- **GIVEN** eine Drift-Transaktion aus `runAsync` hält die Sperre 100 ms, während `_apply` des Koordinators in der Fake-Zeit liest
- **WHEN** der Test „erster Abgleich endet, während eine Datenbankoperation aus runAsync die Sperre hält“ in `workout_watch_test.dart` über `_runWithFrames(tester, coordinator.settle, …)` wartet
- **THEN** endet der Abgleich, und der Koordinator hat den Zustand des Krafttrainings gesendet; mit `await tester.runAsync(coordinator.settle)` endet derselbe Test nicht

#### Scenario: Arbeit endet nie
- **GIVEN** die Aktion endet auch mit Frames nicht
- **WHEN** `_runWithFrames` 50 Runden gewartet hat
- **THEN** scheitert der Test mit dem übergebenen Grund statt nach dem Test-Timeout von 10 Minuten

#### Scenario: Aktion wirft
- **GIVEN** die Aktion wirft synchron oder asynchron
- **WHEN** `_runWithFrames` endet
- **THEN** wirft er denselben Fehler mit seinem Stack, und der Test läuft nicht neben einem vorzeitig beendeten Test weiter

### Requirement: Hinweise zu hängenden Mobile-Tests
`.agents/instructions/mobile.instructions.md` SHALL im Abschnitt „Prüfen“ unter der Regel zur begrenzten Schleife verlangen, Testdaten nicht über `runAsync` in die Warteschlange einer Instanz zu schreiben, die der Screen schon nutzt, sondern eine eigene Instanz über denselben Store zu nehmen. Hängt ein Lauf ohne Ausgabe, SHALL sie verlangen, die Datei einzeln mit `--reporter expanded` zu starten.

#### Scenario: Unterpunkte unter der Regel
- **GIVEN** `.agents/instructions/mobile.instructions.md`
- **WHEN** `git grep -n -e 'eigene Instanz über denselben Store' -e 'reporter expanded' -- .agents/instructions/mobile.instructions.md` läuft
- **THEN** gibt es je genau einen Treffer, beide als Unterpunkte direkt unter dem Punkt mit `_runWithFrames`, der erste mit dem Beispiel `test/ui/cardio/cardio_template_ui_test.dart`

#### Scenario: Testdaten bei offenem Screen
- **GIVEN** ein Widget-Test legt bei offenem Screen Testdaten über ein Repository mit serialisierter Warteschlange an
- **WHEN** er die Mobile-Instructions befolgt
- **THEN** schreibt er über eine eigene Instanz desselben Stores, und der Test hängt nicht hinter dem `load()` des Screens aus der Fake-Zeit
