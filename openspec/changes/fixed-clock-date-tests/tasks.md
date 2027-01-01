# Tasks

## 1. Feste Uhr in den betroffenen Tests

- [x] 1.1 In `calendar_screen_test.dart` die drei Tests mit Tagesbeschriftung über `withClock(Clock.fixed(calendarNow), …)` ausführen. Prüfung: am 2027-01-01 vorher rot, danach `flutter test test/ui/calendar/calendar_screen_test.dart` grün.
- [x] 1.2 In `exercise_statistics_screen_test.dart` den Layout-Test für Textgröße 1,3 und 2,0 mit fester Uhr ausführen. Prüfung: am 2027-01-01 vorher rot, danach `flutter test test/ui/training/exercise_statistics_screen_test.dart` grün.

## 2. Regel

- [x] 2.1 In `.agents/instructions/mobile.instructions.md` unter der Golden-Uhr-Regel den Unterpunkt für Tests ohne Golden ergänzen. Prüfung: `git grep -n "ohne Golden" -- .agents/instructions/mobile.instructions.md` zeigt ihn.

## 3. Abgleich

- [x] 3.1 `dart format --set-exit-if-changed` und `flutter analyze` für die geänderten Dateien sowie `scripts/lint.sh` grün; `git diff origin/main -- apps/mobile/lib '*.png'` leer. Die übrigen Mobile-Tests prüft der CI-Job „Mobile / Flutter tests“ am PR-Head.

## Workflow follow-up

- Change archivieren und `openspec validate --specs --strict` ausführen.
