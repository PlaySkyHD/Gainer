## 1. Skill

- [x] 1.1 create-pull-request: Nachprüfung über den jüngsten `pull_request_target`-Lauf des Heads (abwarten, bei `failure`/`cancelled` neu starten), Dispatch nur ohne PR-Lauf

## 2. Prüfung

- [x] 2.1 `openspec validate recheck-issue-linkage-on-pr-head --strict`
- [x] 2.2 `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'`
