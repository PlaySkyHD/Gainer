# Tasks

## 1. Hinweis am Feld

- [x] 1.1 `BodyMeasurementsDraft` nennt den Wert, den eine mitgenommene Eingabe ersetzt. Prüfung: `body_measurements_draft_test.dart` vergleicht ihn nach jeder Schrittfolge mit dem unabhängigen Soll; der Name des ersten Tests beschreibt das Verhalten.
- [x] 1.2 `GainerTextFieldRow` zeigt einen optionalen Hinweistext unter dem Feld, nach einem Fehlertext und für VoiceOver mit dem Feld. Das Formular „Maße“ zeigt darüber „bisher 90 cm“, auch beim Tippen sofort aktuell. Prüfung: `body_measurements_ui_test.dart` (Beispiel, Fälle ohne Hinweis, `find.bySemanticsLabel`, Sichern ohne Rückfrage, Textgröße 1,5 und 2).

## 2. Schließen

- [x] 2.1 Das X in `GainerSheetHeader` schließt mit `maybePop()`. Prüfung: `gainer_sheet_header_test.dart` mit und ohne sperrenden `PopScope`.
- [x] 2.2 Das Sheet „Maße“ öffnet mit `respectPopScope: true`; der Kommentar in `gainer_sheet_discard_guard.dart` nennt alle Wege. Prüfung: `body_measurements_ui_test.dart` für X, Wischen, Hintergrund und Zurück, je mit und ohne Eingabe.

## 3. Prüfungen

- [x] 3.1 `flutter analyze`, Format, Konventionen (`lints.dart`), kognitive Komplexität, die von `affected_flutter_tests.py` gewählten Tests und alle Goldens ohne Bildänderung grün.
- [x] 3.2 `openspec validate show-replaced-body-measurement --strict` und `scripts/lint.sh` grün.
