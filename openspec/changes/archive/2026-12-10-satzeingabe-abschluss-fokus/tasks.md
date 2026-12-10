# Tasks

## 1. Roter Nachweis

- [x] 1.1 Neuer Widget-Test `apps/mobile/test/ui/training/set_input_focus_test.dart` für Fall A (letzter Satz, Autostart aus), Fall B (erster Satz, Autostart an) und abgelaufene Pause; Prüfung über `testTextInput.isVisible`/`hasAnyClients`, nicht nur `hasFocus`. Prüfung: Lauf auf unverändertem Code ist rot.

## 2. Stabiler Baum

- [x] 2.1 `GainerGlow` mit Schalter `enabled` und immer gleicher Struktur (`CustomPaint`, Painter nur bei Glow); `countGlows` und Glow-Finder zählen nur `enabled`. Prüfung: `test/ui/core/components/gainer_now_panel_test.dart` und Signal-Budget-Tests grün.
- [x] 2.2 `WorkoutBlockCard` baut immer dasselbe Panel (`active`, `glow` als Eigenschaften, fester Kicker-Platz). Prüfung: Fälle A, B und abgelaufene Pause aus 1.1 bleiben grün, auch wenn die Erfassung (noch) sofort läuft; Goldens der Trainingskarten unverändert.

## 3. Abschluss der Eingabe

- [x] 3.1 `ActiveWorkoutController.pendingSetId` und `workout_rules.dart` (`countsAsRecorded`, `isBlockComplete`, `nextOpenSet` mit `pendingSetId`). Prüfung: Unit-Tests in `test/domain/training/workout_rules_test.dart` und `test/ui/training/active_workout_controller_test.dart`.
- [x] 3.2 `WorkoutViewModel`: `typing`-Kennzeichen für `setWeight`, `setRepetitions`, `setRir`; ausstehender Satz in `_editSet`; `settleSet`, `settlePending`; Ausstand endet bei gelöschtem Satz; `applyPreviousValues` schließt einen ausstehenden Satz ab. Prüfung: ViewModel-Tests (keine Folgen beim Tippen, genau eine beim Abschluss, keine bei wieder unvollständigem Satz, Neustart ohne Rückmeldung).
- [x] 3.3 `SetRow`/`_NumberInput`: `onInputSettled` beim Verlassen; Übungskarte ruft `typing: true` und `settleSet`, zeigt Haken, Tönung und Haken-Quadrat erst nach dem Abschluss. Ein fokussiertes Feld ohne eigene Eingabe folgt dem gespeicherten Wert und übernimmt beim Verlassen nichts. Prüfung: Widget-Test zu Kriterien 5, 6 und 8 und Regressionstests „Mit Vorwerten beenden“ und „Satz erledigt“ der Uhr bei fokussiertem leerem Feld in `set_input_focus_test.dart`.
- [x] 3.4 `WorkoutScreen`: aktueller Satz und „ALS NÄCHSTES“ mit gehaltenem Satz; Abschluss bei `hidden`/`paused`, beim Minimieren (Fokus zuerst), vor dem Beenden (Taste und Uhr) und beim Entsorgen. Prüfung: Widget-Tests in `set_input_focus_test.dart` zu Kriterium 7 (Hintergrund, Pause startet, Fokus bleibt), zu „Beenden“ mit laufender Eingabe (Rückmeldung vor dem Trainingsende) und zum Abbau ohne Fokusverlust („Pause starten“ bleibt vorgeschlagen).
- [x] 3.5 Live Activity (`_detailFor`) und Uhr (`_openSet`) nutzen den gehaltenen Satz. Prüfung: Tests in `test/data/services/native/` für Live Activity und Watch-Koordinator mit ausstehendem Satz.

## 4. Bestehende Tests und Prüfungen

- [x] 4.1 Bestehende Widget-Tests, die tippen und Folgen sofort erwarten, um das Verlassen des Feldes ergänzen (`training_interaction_feedback_test.dart`, `rest_timer_workout_test.dart`, `workout_editing_screen_test.dart`; `workout_collapse_test.dart` und `set_row_draft_test.dart` geprüft, sie brauchen keine Änderung). Prüfung: diese Dateien grün.
- [x] 4.2 `flutter analyze`, `dart format --set-exit-if-changed lib test pigeons`, `python3 scripts/check_dart_cognitive_complexity.py` und die betroffenen Testdateien grün; volle Suite und Goldens in der PR-CI.
