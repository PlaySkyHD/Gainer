# Tasks

## 1. Einstellung

- [x] 1.1 `restKindButtons` (Standard an) in `TrainingPreferenceValues`/`TrainingPreferences` inkl. JSON, `==`, `hashCode`, Notifier; Test: Standard, Roundtrip, fehlender Wert = an
- [x] 1.2 `WorkoutViewModel.restKindButtons`/`setRestKindButtons` und Schalter „Zwei Pausentasten“ im Optionen-Sheet; Widget-Test schaltet und prüft Persistenz

## 2. Untere Leiste

- [x] 2.1 Zwei Schnellstarts in `_pauseSlot` (Hervorhebung, Startpfad, Stapeln ab 1,3, Semantik); bei aus die Einzeltaste; Widget-Tests in `rest_timer_workout_test.dart` (Start je Art, Vorwahl, Hervorhebung, über Zahlenleiste, Schalter aus)
- [x] 2.2 Große Schrift und Überlauf: `workout_large_text_test.dart`, `graphit_overflow_test.dart` (1,2/1,3/2,0); Semantik und Signalbudget: `graphit_semantics_test.dart`, `signal_budget_test.dart`

## 3. Prüfungen

- [x] 3.1 `flutter analyze`, `dart format --set-exit-if-changed`, `python3 scripts/check_dart_cognitive_complexity.py`, betroffene Testdateien grün
