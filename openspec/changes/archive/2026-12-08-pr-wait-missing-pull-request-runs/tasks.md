# Tasks

## 1. Erkennung in pr_wait

- [x] 1.1 In `scripts/pr_wait.py` `read_runs` um `event` erweitern und unfertige Linkage-Dispatches immer lesen; `PULL_REQUEST_WORKFLOWS`, Lesezeitpunkt im Snapshot und `missing_run_line` vor `issue_linkage_line` ergänzen. Prüfung: Tests aus 1.2.
- [x] 1.2 In `tests/skills/test_pr_wait.py` Standardläufe in der Snapshot-Fabrik und Tests ergänzen: (a) keine PR-Läufe, PR älter als 5 Minuten → pending mit Close/Reopen ohne „Sonar: not expected“ (vor dem Fix rot), (b) PR jünger → „not created yet“, (c) alle Läufe → unverändert, (e) nur Linkage fehlt → Dispatch-Befehl, mit Check oder laufendem Dispatch keine neue Dispatch-Zeile, (f) gestapelter PR mit anderer Basis → keine Zeile, (d) Offline-Abgleich der Konstante mit `.github/workflows`. Prüfung: `python3 -m unittest discover -s tests/skills -p 'test_pr_wait.py'`.

## 2. Skill und Prüfungen

- [x] 2.1 `.agents/skills/create-pull-request/SKILL.md`: Absatz zu fehlenden PR-Läufen vor Schritt 1 (REST-Close/Reopen, verspätete Läufe abwarten), Schritt 4 auf „nur Linkage fehlt“ eingrenzen. Prüfung: `python3 scripts/check_skill_layers.py`, `git grep -n "pull_request runs missing" -- .agents scripts`.
- [x] 2.2 Gesamtprüfung: `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün, Coverage gemessen wie in `sonar-backend.yml`, `openspec validate pr-wait-missing-pull-request-runs --strict` grün.

## Workflow follow-up

- Change archivieren und `openspec validate --specs --strict` ausführen.
