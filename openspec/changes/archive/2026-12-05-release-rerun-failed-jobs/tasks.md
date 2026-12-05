# Tasks

## 1. Anleitung

- [x] 1.1 `.agents/skills/release/SKILL.md` Schritt 7: Rerun `gh run rerun <run-id> --failed` für diagnostizierte vorübergehende Runner-Fehler (Verweis auf `pr-delivery/references/merge-gate.md`), erneuter Dispatch mit denselben Werten nur nach behobener Ursache in Workflow, Skripten oder Konfiguration, bei Fehler im Code des Release-Commits neuer Ziel-Commit mit neuer Zustimmung. Prüfung: Test aus 2.1.
- [x] 1.2 `deploy/RUNBOOK.md` Abschnitt „Release“, Absatz zu `publish`: beide Wege widerspruchsfrei zum Skill ergänzen. Prüfung: Test aus 2.1.

## 2. Prüfung

- [x] 2.1 `tests/skills/test_release_workflow.py`: Test, dass Skill und Runbook `gh run rerun <run-id> --failed`, den erneuten Dispatch und den neuen Ziel-Commit bei Fehlern im Release-Commit nennen; `python3 -m unittest tests/skills/test_release_workflow.py` grün.
- [x] 2.2 `openspec validate release-rerun-failed-jobs --strict` grün.
