# Tasks

## 1. Shell-Gruppe begrenzen

- [x] 1.1 Test „Schließen endet, während eine Transaktion aus der Fake-Zeit die Sperre hält“ ergänzen. Prüfung: mit dem alten Tear-down hängt er bis zum Timeout.
- [x] 1.2 `fixture.dispose` im Tear-down und `readActiveWorkout` in „geschlossener Screen mit Fehlwerten …“ über `_runWithFrames` ausführen. Prüfung: Test aus 1.1 besteht, `git grep -n 'runAsync(fixture.dispose)' -- apps/mobile/test/ui/training/workout_watch_test.dart` ohne Treffer.
- [x] 1.3 `_shellTimeout` von 2 Minuten für alle Tests der Gruppe. Prüfung: ein absichtlich hängender Fall (nicht committet) scheitert nach 2 Minuten mit seinem Testnamen.

## 2. Gesamtprüfung

- [x] 2.1 Die ganze Datei dreimal hintereinander und `flutter analyze` ausführen. Prüfung: alles grün.
