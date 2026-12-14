# Tasks

## 1. Watch-Test

- [x] 1.1 In `apps/mobile/test/ui/training/workout_watch_test.dart` den Helfer `_untilNoActiveWorkout(tester, fixture)` ergänzen (höchstens 50-mal `settle`, danach `readActiveWorkout` über `_runWithFrames`, Abbruch bei `null`) und im Test „offener Screen mit Fehlwerten …“ das einzelne `settle` vor der Prüfung ersetzen; das `expect` erhält `reason: 'Das Beenden von der Uhr ist gespeichert.'`. Prüfung: `git grep -n -B3 -A1 'isNull' -- apps/mobile/test/ui/training/workout_watch_test.dart` zeigt den Helfer vor dem `expect` und den `reason` danach.
- [x] 1.2 Rot vor dem Fix, grün danach. Prüfung (nicht committete Kopien der Datei): Ein `settle`, das nur `runAsync(Duration.zero)` gibt, simuliert einen langsamen Runner. Mit einem einzelnen solchen `settle` und dem Lesen über `tester.runAsync` scheitert der Test (Test-Timeout nach 10 Minuten), mit `_untilNoActiveWorkout` ist er grün.
- [x] 1.3 Wiederholung. Prüfung: `flutter test test/ui/training/workout_watch_test.dart` läuft 20-mal hintereinander grün.
- [x] 1.4 `git grep -n -E 'coordinator\.(settle|drainCommands|dispose)' -- apps/mobile/test/ui/training/workout_watch_test.dart` zeigt weiter nur Argumente von `_runWithFrames`.

## 2. Abgleich

- [x] 2.1 `dart format --set-exit-if-changed test/ui/training/workout_watch_test.dart` und `flutter analyze test/ui/training/workout_watch_test.dart` grün; `git diff --stat origin/main` nennt außer dem Change nur die Testdatei.

## Workflow follow-up

- Change archivieren und `openspec validate --specs --strict` ausführen.
