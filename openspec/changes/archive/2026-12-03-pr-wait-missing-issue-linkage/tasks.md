## 1. Wartehelfer

- [x] 1.1 `scripts/pr_wait.py`: `fetch_snapshot` speichert die Workflow-Läufe des Heads mit `path` und `conclusion` in `snapshot.runs`; `expected_sonar` erhält weiter die Pfadmenge daraus.
- [x] 1.2 `check_lines`: abgeschlossener Lauf von `.github/workflows/issue-linkage.yml` ohne Check „Issue linkage“ ergibt eine Pending-Zeile mit Dispatch-Befehl (Repository aus der PR-URL), bei `startup_failure` mit Zusatz.

## 2. Tests und Validierung

- [x] 2.1 `tests/skills/test_pr_wait.py`: Startfehler ohne Check ist `pending` mit Dispatch-Befehl und Zusatz; mit erfolgreichem Check „Issue linkage“ oder noch unfertigem Lauf `ready` (zuerst rot gegen den alten Stand).
- [x] 2.2 `python3 -m unittest discover -s tests/skills -p 'test_*.py'` und `python3 scripts/check_skill_layers.py` grün.
- [x] 2.3 Change vor dem Review vor dem Push archivieren und `openspec validate --specs --strict` grün.
