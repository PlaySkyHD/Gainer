# Tasks

## 1. Satzfelder

- [x] 1.1 `set_row.dart`: `draft` aus `_NumberInput` entfernen, Platzhalter immer `readoutMPlaceholder`/`placeholderText`; `current` für Kontur, Satznummer, Haken und Fuß behalten (Test: `set_row_draft_test.dart`)
- [x] 1.2 Controllerbasierte Vorschlagskennzeichnung: Beschriftung „Vorschlag“ unter dem Feld, reservierter Platz in offenen Zeilen mit Vorwert, Fehler ersetzt die Zeile, Semantik „Vorwert <Wert>, Vorschlag, noch nicht eingetragen“ (Test: `set_row_draft_test.dart`)

## 2. Prüfungen

- [x] 2.1 `set_row_draft_test.dart` und `workout_editing_screen_test.dart`: dezente Vorschläge in aktuellem und späterem Satz, Fokus im vorherigen Satz, gemischte Zeile, „102,“, ungültige Eingabe, Löschen, Übernahme, gespeicherte Werte vor/nach Aktionen, keine Zeilenhöhenänderung beim Tippen
- [x] 2.2 Semantik und Layout: VoiceOver-Wert vor/nach Eingabe, keine doppelte Ansage; 320 pt bei Textgröße 1,0/1,3/2,0 ohne Überlauf (`workout_large_text_test.dart`); Kontrast der Caption auf ihrer Fläche über bestehende Theme-Kontrastprüfung
- [x] 2.3 Betroffene Tests aus dem Prüfplan, `flutter analyze` und `dart format` grün; betroffene Goldens gezielt über `goldens.yml` erneuern
