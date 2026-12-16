## MODIFIED Requirements

### Requirement: Speichern nach dem Beenden im Watch-Test begrenzt abwarten
`apps/mobile/test/ui/training/workout_watch_test.dart` SHALL nach dem Beenden `readActiveWorkout` nicht direkt nach einem `settle` auf `null` prüfen. Ein Helfer SHALL höchstens 50 Runden aus `settle`, echter Wartezeit über `runAsync` und Lesen über `_runWithFrames` (nicht `tester.runAsync`) drehen, beim ersten `null` enden und sonst mit Rundenzahl, Sichtbarkeit der Rückfrage und `endedAtUtc` scheitern. Der Tipp SHALL hinter `findsOneWidget` stehen und bei verfehltem Hit-Test scheitern.

#### Scenario: Keine Prüfung auf null direkt nach settle
- **GIVEN** `apps/mobile/test/ui/training/workout_watch_test.dart`
- **WHEN** `git grep -n -B3 -A1 'isNull' -- apps/mobile/test/ui/training/workout_watch_test.dart` läuft
- **THEN** steht vor jedem `expect` auf `isNull` der Aufruf von `_untilNoActiveWorkout`, und das `expect` hat einen `reason`

#### Scenario: Speichern dauert länger als ein settle
- **GIVEN** das Speichern nach „Ohne Werte beenden“ braucht mehr Echtzeit, als ein `settle` gibt (nachgestellt mit einem `settle`, das nur `runAsync(Duration.zero)` gibt)
- **WHEN** der Test „offener Screen mit Fehlwerten: die Rückfrage bleibt stehen und beendet“ über `_untilNoActiveWorkout` wartet
- **THEN** findet er kein aktives Training mehr; liest er stattdessen einmal über `tester.runAsync(readActiveWorkout)`, scheitert er oder hängt bis zum Test-Timeout, weil das Speichern aus der Fake-Zeit die Sperre von Drift hält

#### Scenario: Beenden wird nie geschrieben
- **GIVEN** jedes Lesen endet, liefert aber weiter das aktive Training
- **WHEN** `_untilNoActiveWorkout` 50 Runden gewartet hat
- **THEN** scheitert der Test mit dem Grund „Das Beenden von der Uhr ist gespeichert.“ samt Rundenzahl, Sichtbarkeit der Rückfrage und `endedAtUtc` statt nach dem Test-Timeout

#### Scenario: Speichern hält die Sperre dauerhaft
- **GIVEN** das Speichern hält die Sperre von Drift länger, als ein `_runWithFrames` wartet
- **WHEN** `_untilNoActiveWorkout` liest
- **THEN** scheitert der Test nach höchstens 50 Runden von `_runWithFrames` mit dem Grund „Das aktive Training ist gelesen.“ statt nach dem Test-Timeout

#### Scenario: Tipp ohne Wirkung
- **GIVEN** der Tipp auf „Ohne Werte beenden“ löst kein Beenden aus (nachgestellt, indem der Tipp entfällt)
- **WHEN** `_untilNoActiveWorkout` 50 Runden gewartet hat
- **THEN** scheitert der Test mit einer Meldung, die die noch sichtbare Rückfrage „Training beenden?“ nennt

#### Scenario: Tipp verfehlt die Taste
- **GIVEN** der Tipp trifft im Hit-Test ein anderes Widget als das gesuchte
- **WHEN** der Test tippt
- **THEN** scheitert er sofort am Tipp, weil `WidgetController.hitTestWarningShouldBeFatal` gesetzt ist, und nach dem Test ist der Schalter wieder auf dem vorherigen Wert
