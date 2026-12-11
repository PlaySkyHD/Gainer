# Proposal

## Why

`apps/mobile/test/ui/training/workout_watch_test.dart` hängt in der CI sporadisch 10 Minuten (#917). Zuletzt geschah das zweimal hintereinander am selben Head von PR #932 (Run 48674270107, „App tests with coverage (shard 1 of 4)“), davor bei PR #911 und auf main. Der Test ruft `await tester.runAsync(coordinator.settle)` und `await tester.runAsync(coordinator.drainCommands)` auf. `settle` gibt die Warteschlange des `WatchSessionCoordinator` zurück, deren `_apply` in der Fake-Zeit des Tests läuft. `runAsync` pumpt keine Frames. Läuft eine Fortsetzung von `_apply` in echter Zeit weiter, bleibt die nächste Fake-Zeit-Fortsetzung bis zum Test-Timeout stehen. Das Log passt dazu: Nach dem Timeout pumpt der Tear-down Frames, und der hängende Test läuft weiter (`Guarded function conflict`).

Nachgestellt ist der Hänger am aktuellen Code mit einer Drift-Transaktion aus `runAsync`, die die Sperre hält, während `_apply` liest. Die alte Form endet dann nicht; die begrenzte Schleife endet nach rund 120 ms. Für `dispose` löst die Datei das Problem schon mit `_settleDispose`. `.agents/instructions/mobile.instructions.md` nennt die Schleife bisher nur für `MobileAuthController.logout()`.

## What Changes

- `workout_watch_test.dart`: `_settleDispose` wird zu `_runWithFrames(tester, action, reason)` verallgemeinert.
  - Der Helfer startet `action` ohne `await`, wechselt höchstens 50-mal zwischen `runAsync` mit 10 ms Verzögerung und `pump(100 ms)`, wirft danach einen Fehler von `action` weiter und prüft `done` mit `reason`.
  - `coordinator.settle`, `coordinator.drainCommands` und `coordinator.dispose` laufen nur noch über ihn.
  - Neuer Test „erster Abgleich endet, während eine Datenbankoperation aus runAsync die Sperre hält“: `setUpShell(tester, holdDatabaseLock: true)` hält die Drift-Sperre 100 ms aus `runAsync`. Mit der alten Form hängt er, mit dem Helfer ist er grün.
- `mobile.instructions.md`, Abschnitt „Prüfen“: Der Punkt zu `logout()` wird zur allgemeinen Regel für `runAsync` mit Fake-Zeit-Arbeit, die einen Fake-Timer braucht oder zwischendurch in echter Zeit weiterläuft, mit `_settleLogout` und `_runWithFrames` als Beispielen.
  - Unterpunkte aus #917 (Kommentar zu #837): Testdaten nicht über `runAsync` in die Warteschlange einer Instanz schreiben, die der Screen schon nutzt.
  - Hängt ein Lauf ohne Ausgabe, die Datei einzeln mit `--reporter expanded` starten.

Non-Goals: keine Änderung an `WatchSessionCoordinator` oder anderem Produktcode, an `settle` in `training_test_support.dart` und an anderen Testdateien mit `runAsync`. Kein kürzerer globaler Test-Timeout: `flutter test --timeout` beendet einen hängenden `testWidgets` nicht (#917, Kommentar zu #837).

Security-Auswirkungen: keine. Breaking Changes: keine.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `agent-workflows`: zwei neue Anforderungen an die Mobile-Instructions, Abschnitt „Prüfen“, samt Beispiel in `workout_watch_test.dart`. Die erste betrifft die begrenzte Schleife statt `runAsync` bei Arbeit in Fake-Zeit, die zweite Hinweise zu hängenden Mobile-Tests.

Das Issue nennt `training-session` als Ziel-Capability. Das Verhalten „Training von der Uhr beenden“ ändert sich nicht, die Anforderung dort bleibt gleich. Die Regel gehört wie „Mobile-Instructions für Widget-Tests mit Anmeldung“ zu `agent-workflows`.

## Impact

Betroffen sind nur `apps/mobile/test/ui/training/workout_watch_test.dart` und `.agents/instructions/mobile.instructions.md`. Laufzeit, Datenverarbeitung, MCP-Tools, Privacy-Artefakte, Oberfläche und Motion bleiben unverändert.
