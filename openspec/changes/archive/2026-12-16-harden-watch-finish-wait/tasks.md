# Tasks

## 1. Watch-Test härten

- [x] 1.1 `_untilNoActiveWorkout` wartet je Runde zusätzlich 20 ms echt über `runAsync`, liest weiter über `_runWithFrames` und scheitert nach 50 Runden mit Rundenzahl, Sichtbarkeit der Rückfrage und `endedAtUtc`; Beleg: vorübergehend entfallener Tipp liefert die Meldung mit sichtbarer Rückfrage, danach zurückgenommen
- [x] 1.2 Der Tipp auf „Ohne Werte beenden“ steht hinter `findsOneWidget`, mit `hitTestWarningShouldBeFatal` per `addTearDown` zurückgesetzt und `pump()` danach; Beleg: vorübergehend verfehlter Tipp (Ziel hinter dem Dialog) scheitert sofort, danach zurückgenommen
- [x] 1.3 `TZ=Europe/Berlin flutter test test/ui/training/workout_watch_test.dart` zehnmal hintereinander grün, parallel zu einem zweiten `flutter test`-Lauf; `flutter analyze` und `dart format` ohne Befund

## 2. Spec

- [x] 2.1 `tools/openspec/openspec.sh validate harden-watch-finish-wait --strict` grün

## Workflow follow-up

- Change archivieren und `tools/openspec/openspec.sh validate --specs --strict` ausführen.
