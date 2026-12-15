# Tasks

## 1. pr-delivery

- [x] 1.1 In `.agents/skills/pr-delivery/SKILL.md` Schritt 5 die Job-Limit-Regel erweitern: jeder Schritt vor „Run complete native XCTest suite“ `success`, dieser Schritt `success` oder `cancelled` mit Prüfbefehl `gh api repos/<repo>/actions/jobs/<job-id>/logs > <log>` (Exit 0, Datei nicht leer) und danach `grep -c -E "Test Case '.*' failed|with [1-9][0-9]* failures?" <log>` = `0`; sonst, auch bei nicht lesbarem Log, Testschritt diagnostizieren. Dieselbe Diff-Bedingung und genau ein Rerun. Prüfung: `git grep -n 'failures?' -- .agents/skills/pr-delivery/SKILL.md` zeigt Schritt 5.
- [x] 1.2 In Schritt 5 den Weg nach gescheitertem Rerun ergänzen (Option B): nur Job-Limit ohne Testfehler, Diff ändert weder `NATIVE` aus `scripts/ci_changes.py` noch `scripts/Verify-Mobile.ps1` oder `.github/workflows/mobile.yml`, Beleg `Test Suite 'All tests' passed` mit 0 Fehlern am aktuellen Head → hybrid fragt um Merge-Freigabe für diesen Head, agentic meldet Blocker mit Frage und Beleg; ohne Beleg Blocker. Schritt 8 verweist bei roten Belegen auf diese einzige Ausnahme der Merge-Kriterien. Prüfung: `git grep -n -e "All tests" -e "einzigen Ausnahme" -- .agents/skills/pr-delivery/SKILL.md`.
- [x] 1.3 In `.agents/skills/pr-delivery/references/merge-gate.md` die Rerun-Zeile um einen Verweis auf Schritt 5 für das Job-Limit ohne Testfehler ergänzen, ohne die Bedingung zu wiederholen, und bei der Grün-Pflicht die Ausnahme „Merge-Freigabe des Nutzers für diesen Head nach Schritt 5“ nennen. Prüfung: `git grep -n -i 'freigabe' -- .agents/skills/pr-delivery/references/merge-gate.md`.

## 2. Abgleich

- [x] 2.1 Prüfbefehl gegen die drei Jobs aus Run 49415117214 (152101418174, 152110007942, 152119739048) ausführen; jeder Abruf endet mit Exit 0 und nicht leerer Datei, jeder Zählwert ist `0`.
- [x] 2.2 `python3 scripts/check_skill_layers.py`, `python3 -m unittest discover -s tests/skills` und `scripts/lint.sh` grün; `git diff --stat origin/main` nennt außer dem Change nur die beiden Skill-Dateien.

## Workflow follow-up

- Change archivieren und `openspec validate --specs --strict` ausführen.
