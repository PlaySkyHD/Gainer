# Tasks

## 1. Tests zuerst

- [x] 1.1 Widget-Tests in `apps/mobile/test/ui/training/training_interaction_feedback_test.dart`, Gruppe „Rückfragen in Sheets“, für X, Hintergrund und Zurück mit und ohne Änderung, ungültigen Bereich und das direkte Schließen über „Fertig“, „Superset lösen“ und „Entfernen“. Prüfung: Die Fälle „X mit Änderung“ und „neuer Block ohne Änderung“ sind vor der Lösung rot.

## 2. Lösung

- [x] 2.1 X in `cardio_block_sheet.dart` und `plan_entry_editor_sheet.dart` über `maybePop()` schließen. Prüfung: Tests aus 1.1 zum X grün.
- [x] 2.2 In `cardio_block_sheet.dart` `widget.isNew` aus `isDirty` entfernen. Prüfung: Tests aus 1.1 zum neuen Block grün.

## 3. Prüfungen

- [x] 3.1 Testbefehl aus `scripts/affected_flutter_tests.py`, `flutter analyze` und `dart format --set-exit-if-changed` grün; kein Golden im Diff (den Bildvergleich prüft die CI).
