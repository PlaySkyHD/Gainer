# Tasks

## 1. Watch-Test

- [x] 1.1 In `apps/mobile/test/ui/training/workout_watch_test.dart` einen Test „erster Abgleich endet, während eine Datenbankoperation aus runAsync die Sperre hält“ ergänzen: `setUpShell(tester, holdDatabaseLock: true)` startet vor `coordinator.activate()` in `runAsync` ohne `await` eine Drift-Transaktion mit 100 ms echter Verzögerung; der Test erwartet den gesendeten Zustand des Krafttrainings. Prüfung: mit `await tester.runAsync(coordinator.settle)` endet er nicht (äußeres `timeout -s INT 90`, „did not complete“), mit `_runWithFrames` ist er grün.
- [x] 1.2 In derselben Datei `_settleDispose` zu `_runWithFrames(tester, action, reason)` verallgemeinern und `coordinator.settle`, `coordinator.drainCommands` und `coordinator.dispose` darüber aufrufen. Prüfung: `git grep -n -E 'coordinator\.(settle|drainCommands|dispose)' -- apps/mobile/test/ui/training/workout_watch_test.dart` zeigt nur Argumente von `_runWithFrames`; `flutter test test/ui/training/workout_watch_test.dart` grün.
- [x] 1.3 `_runWithFrames` gibt einen Fehler der Aktion weiter und scheitert bei einer Aktion, die nie endet, mit dem Grund. Prüfung (nicht committeter Wegwerf-Test mit dem Helfer): synchroner und asynchroner `StateError` kommen beim Aufrufer an; `Completer<void>().future` scheitert mit dem Grund nach rund 0,6 s echter Zeit.
- [x] 1.4 Wiederholung wie in der CI. Prüfung: `flutter test --coverage test/ui/training/workout_watch_test.dart` läuft 20-mal hintereinander ohne Timeout und Fehler.

## 2. Mobile-Instructions

- [x] 2.1 In `.agents/instructions/mobile.instructions.md`, Abschnitt „Prüfen“, den Punkt zu `MobileAuthController.logout()` zur allgemeinen Regel für `runAsync` mit Fake-Zeit-Arbeit verallgemeinern, die einen Fake-Timer braucht oder zwischendurch in echter Zeit weiterläuft, mit `_settleLogout` und `_runWithFrames` als Beispielen. Prüfung: `git grep -n '_runWithFrames' -- .agents/instructions/mobile.instructions.md` zeigt genau eine Zeile im Abschnitt „Prüfen“ mit beiden Beispielen; `git grep -n '_settleLogout' -- apps/mobile/test/ui/access/invitation_link_prompt_test.dart` belegt das erste Beispiel.
- [x] 2.2 Darunter die Unterpunkte „eigene Instanz über denselben Store“ (Beispiel `test/ui/cardio/cardio_template_ui_test.dart`, „Limit beim Sichern erreicht“) und „`--reporter expanded`“ ergänzen. Prüfung: `git grep -n -e 'eigene Instanz über denselben Store' -e 'reporter expanded' -- .agents/instructions/mobile.instructions.md` zeigt je eine Zeile; `git grep -n 'Limit beim Sichern erreicht' -- apps/mobile/test/ui/cardio/cardio_template_ui_test.dart` belegt das Beispiel.

## 3. Abgleich

- [x] 3.1 `dart format --set-exit-if-changed test/ui/training/workout_watch_test.dart` und `flutter analyze test/ui/training/workout_watch_test.dart` grün; `python3 scripts/check_skill_layers.py` grün; `git diff --stat $(git merge-base origin/main HEAD)` nennt außer dem Change nur die beiden Dateien.

## Workflow follow-up

- Change archivieren und `openspec validate --specs --strict` ausführen.
