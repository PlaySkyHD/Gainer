## ADDED Requirements

### Requirement: Vergleichswert für Listener ohne late-Initialisierer

Die Mobile-Instructions SHALL in „Aufbau“ festhalten, dass ein Vergleichswert für einen Listener („zuletzt gesehen“) nie ein `late`-Feld mit Initialisierer ist, weil Dart ihn erst beim ersten Zugriff liest und die erste Änderung verloren geht. Er SHALL in `initState` beziehungsweise im Konstruktor zugewiesen werden, bevor `addListener` läuft.

#### Scenario: Regel im Abschnitt „Aufbau“
- **GIVEN** `.agents/instructions/mobile.instructions.md`
- **WHEN** `git grep -n '_dayHintDay' -- .agents/instructions/mobile.instructions.md` läuft
- **THEN** gibt es genau einen Treffer im Abschnitt „Aufbau“. Er nennt `late` mit Initialisierer, den ersten Zugriff, `initState` und Konstruktor vor `addListener` sowie `calendar_screen.dart`

### Requirement: Hängende Widget-Tests begrenzen

Die Mobile-Instructions SHALL unter `tester.runAsync(f)` festhalten: Auch ein abgeschlossenes Future aus der Fake-Uhr hängt, wenn `f` erst nach einem Schritt in echter Zeit darauf wartet; Dienste ohne `await` beenden und begrenzt pumpen. `flutter test --timeout` wirkt nicht auf `testWidgets`; dort gelten 10 Minuten oder das eigene `timeout:`. Mögliche Hänger SHALL `timeout 120 flutter test` begrenzen.

#### Scenario: Hänger beim Beenden eines Dienstes
- **GIVEN** `.agents/instructions/mobile.instructions.md`
- **WHEN** `git grep -n 'disposeScheduler' -- .agents/instructions/mobile.instructions.md` läuft
- **THEN** gibt es genau einen Treffer als Unterpunkt von `tester.runAsync(f)` im Abschnitt „Prüfen“. Er nennt den Schritt in echter Zeit, `await subscription.cancel()` und `reminder_test_support.dart`

#### Scenario: Wirkung von --timeout
- **GIVEN** `.agents/instructions/mobile.instructions.md`
- **WHEN** `git grep -n 'timeout 120 flutter test' -- .agents/instructions/mobile.instructions.md` läuft
- **THEN** gibt es genau einen Treffer als Unterpunkt von `tester.runAsync(f)` im Abschnitt „Prüfen“, vor „Das gilt auch für ein reines Lesen“. Er nennt `testWidgets`, 10 Minuten und das eigene `timeout:`
