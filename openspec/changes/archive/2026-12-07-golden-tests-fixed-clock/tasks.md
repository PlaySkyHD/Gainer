# Tasks

## 1. Instructions ergänzen

- [x] 1.1 In `.agents/instructions/mobile.instructions.md`, Abschnitt „Prüfen“, direkt nach dem Punkt „Goldens passen zu x86-64-Linux …“ die Regel „Golden-Tests rendern nie mit der echten Uhr“ mit `clock`, `now`, `today`, festem Zeitpunkt mittags, Beispiel `test/ui/body/health_review_screen_test.dart` und Bezug auf PR #731 ergänzen. Prüfung: `git grep -n "Golden-Tests rendern nie mit der echten Uhr" -- .agents/instructions/mobile.instructions.md` zeigt die Zeile direkt nach dem Plattform-Punkt; `git grep -n "_goldenNow" -- apps/mobile/test/ui/body/health_review_screen_test.dart` belegt das Beispiel.

## 2. Abgleich

- [x] 2.1 Lesevergleich mit den Fake-Uhr-Punkten in `mobile.instructions.md` und mit `apps/mobile/README.md` („Golden tests“): kein Widerspruch, README unverändert (`git diff --stat origin/main -- apps/mobile/README.md` leer); `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün.

## Workflow follow-up

- Change archivieren und `openspec validate --specs --strict` ausführen.
