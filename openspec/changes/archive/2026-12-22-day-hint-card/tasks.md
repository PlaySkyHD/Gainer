# Tasks

## 1. Regel

- [x] 1.1 `dayHint` mit Rangfolge, Schalter, laufendem und beendetem Training. Prüfung: `test/domain/training/day_hint_test.dart` (K1–K6, 360/361 Minuten, 7/8 Tage, Reihenfolge).

## 2. Daten und Zustand

- [x] 2.1 `LocalDayHintSource` und Merker `dayHint:dismissedDay`. Prüfung: `test/ui/calendar/day_hint_view_model_test.dart` (Neustart, zwei Konten).
- [x] 2.2 `DayHintViewModel` mit Rechnung nur bei geänderten Eingaben. Prüfung: `day_hint_view_model_test.dart` (Tageswechsel, Fehler, fehlschlagendes Speichern, Trainingsende).

## 3. Oberfläche

- [x] 3.1 Karte und Einbau in die Übersicht. Prüfung: `test/ui/calendar/day_hint_card_test.dart` (eine Karte, keine zweite Signaltaste, Nachholen, ×, andere Tage, 320 pt bei Textgröße 2, VoiceOver).
- [x] 3.2 Golden mit Deload; geänderte Kalender-Goldens. Prüfung: Workflow `goldens.yml` und CI.
