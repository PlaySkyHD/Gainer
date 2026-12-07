# Tasks

## 1. Instruction

- [x] 1.1 In `.agents/instructions/agent-config.instructions.md` `python:S1871` und `python:S5906` mit Abhilfe ans Ende der Sonar-Liste anhängen und direkt danach den Punkt zum Sonar-Gate (80 % neue Zeilen, `fail_under` getrennt, Subprozess-Hinweis, Vorbild `run_script`, `COVERAGE_FILE` im Temp-Verzeichnis) ergänzen. Prüfung: `git grep -n 'S1871\|S5906\|COVERAGE_FILE\|run_script' -- .agents/instructions/agent-config.instructions.md` zeigt die Stellen, kein Host-Pfad im Text, `python3 scripts/check_skill_layers.py` grün.

## 2. Gitignore

- [x] 2.1 `.gitignore` um `.coverage` bei `__pycache__/`/`*.pyc` ergänzen. Prüfung: `python3 -m coverage run --rcfile=.coveragerc-skills -m unittest tests/skills/test_review_brief.py` (coverage aus `tools/skills/requirements.txt`, ohne `COVERAGE_FILE`) im Repo-Root, danach zeigt `git status --short` kein `.coverage` und `git check-ignore -v .coverage` nennt die neue Zeile; `.coverage` danach löschen.

## 3. Gesamtprüfung

- [x] 3.1 `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün, `openspec validate agent-config-coverage-gate --strict` und `openspec validate --specs --strict` mit der gepinnten CLI grün.

## Workflow follow-up

- Change archivieren (`openspec archive agent-config-coverage-gate -y`) und `openspec validate --specs --strict` erneut ausführen.
