## 1. Wartehelfer

- [x] 1.1 `scripts/pr_wait.py`: `fetch_snapshot` speichert die Workflow-Läufe des Heads mit `path` und `conclusion` (mit `id` und `status`) in `snapshot.runs`; `expected_sonar` erhält weiter die Pfadmenge daraus.
- [x] 1.2 `check_lines`: Lauf von `.github/workflows/issue-linkage.yml` ohne Check „Issue linkage“ ergibt eine Pending-Zeile: unfertiger Lauf → warten ohne Dispatch; gestarteter Lauf → `gh run rerun <id>` des jüngsten; nur `startup_failure` → Dispatch-Befehl mit Zusatz (Repository aus der PR-URL).

- [x] 1.3 `read_runs`: Läuft `issue-linkage.yml` am Head, zusätzlich unfertige `workflow_dispatch`-Läufe (`queued`, `in_progress`) des Workflows lesen; sie ergeben „warten“.

## 2. Tests und Validierung

- [x] 2.1 `tests/skills/test_pr_wait.py`: nur Startfehler → `pending` mit Dispatch; `failure`/`cancelled` → Rerun des jüngsten; laufender Lauf oder laufender Dispatch → Warten ohne Dispatch; fremder Workflow und vorhandener Check „Issue linkage“ → `ready` (zuerst rot gegen den alten Stand).
- [x] 2.2 `python3 -m unittest discover -s tests/skills -p 'test_*.py'` und `python3 scripts/check_skill_layers.py` grün.
- [x] 2.3 Change vor dem Review vor dem Push archivieren und `openspec validate --specs --strict` grün.
