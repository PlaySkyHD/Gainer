# Tasks

## 1. Regel

- [x] 1.1 In `.agents/instructions/mobile.instructions.md`, Abschnitt „Prüfen“, nach der Regel zu `MobileAuthController.logout()` und vor den Sonar-Punkten die Zeile aus #763 einfügen. Prüfung: `git grep -n loadGainerFonts -- .agents/instructions/mobile.instructions.md` liefert genau einen Treffer nach „## Prüfen“.

## 2. Week-Review-Tests

- [x] 2.1 `_input`, `_session` und `_pumpSheet` aus `week_review_visual_widget_test.dart` nach `week_review_test_support.dart` verschieben (`sheetInput`, `pumpWeekReviewSheet`). Prüfung: `flutter test --reporter failures-only --exclude-tags golden test/ui/week_review` grün.
- [x] 2.2 Test „390-pt-Telefon mit Geist …“ in die neue Datei `week_review_real_font_test.dart` mit `setUpAll(loadGainerFonts)` ziehen, eigenen `FontLoader` und `dart:io` entfernen. Prüfung: Test grün; `git grep -n FontLoader -- apps/mobile/test/ui/week_review` ohne Treffer.
- [x] 2.3 In `week_review_visual_widget_test.dart` einen Test ergänzen, der mit der Testschrift bei 374 pt Sheetbreite die Beschriftung über den Zellen prüft. Prüfung: Test grün.

## 3. Prüfungen

- [x] 3.1 `flutter analyze --fatal-infos`, `dart format --set-exit-if-changed lib test pigeons`, `python3 scripts/check_skill_layers.py`, `python3 -m unittest discover -s tests/skills -p 'test_*.py'` und `openspec validate real-font-widget-tests --strict` grün.

## Workflow follow-up

- Change archivieren und `openspec validate --specs --strict` ausführen.
