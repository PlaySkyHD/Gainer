# Tasks

## 1. Instructions ergänzen

- [x] 1.1 In `.agents/instructions/mobile.instructions.md`, Abschnitt „Prüfen“, direkt nach dem Punkt „Ein Bugfix-Test schlägt ohne den Fix fehl …“ die Tastaturregel (`tester.testTextInput.isVisible` statt nur `focusNode.hasFocus`, Grund, #816, Beispiel `_expectKeyboardOpen` in `test/ui/training/set_input_focus_test.dart`) ergänzen. Prüfung: `git grep -n 'testTextInput.isVisible' -- .agents/instructions/mobile.instructions.md` zeigt genau eine Zeile direkt nach dem Bugfix-Punkt; `git grep -n '_expectKeyboardOpen' -- apps/mobile/test/ui/training/set_input_focus_test.dart` belegt das Beispiel.
- [x] 1.2 Direkt danach den Timer-Hinweis (`activeWorkoutWithTimers(harness, fixture)` aus `test/ui/training/rest_timer_test_support.dart`, `ActiveWorkoutController(harness.repository)` ohne `restTimer`) ergänzen. Prüfung: `git grep -n 'activeWorkoutWithTimers' -- .agents/instructions/mobile.instructions.md` zeigt genau eine Zeile im Abschnitt „Prüfen“; `git grep -n 'ActiveWorkoutController activeWorkoutWithTimers' -- apps/mobile/test/ui/training/rest_timer_test_support.dart` und `git grep -n 'get restTimer' -- apps/mobile/lib/ui/features/training/active_workout_controller.dart` belegen Helfer und Getter.

## 2. Abgleich

- [x] 2.1 Lesevergleich mit den Nachbarpunkten in „Prüfen“ (frischer Worktree, roter Bugfix-Test, Lazy-Listen, Fake-Uhr): kein Widerspruch; `git diff --stat origin/main` nennt außer dem Change nur `.agents/instructions/mobile.instructions.md`; `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün.

## Workflow follow-up

- Change archivieren und `openspec validate --specs --strict` ausführen.
