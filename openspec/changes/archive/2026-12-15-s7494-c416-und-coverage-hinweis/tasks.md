# Tasks

## 1. agent-config-Instruction

- [x] 1.1 S7494-Eintrag in `.agents/instructions/agent-config.instructions.md` um C416, umformende Comprehension und Vorbild `tests/skills/test_testflight_refresh.py` ergänzen. Prüfung: `git grep -n 'C416' -- .agents/instructions/agent-config.instructions.md` trifft den S7494-Eintrag, der auch das Vorbild nennt.
- [x] 1.2 Punkt „Sonar-Gate“ um das gepinnte `coverage` unter `.venv-lint/bin/coverage` ergänzen. Prüfung: `git grep -n '.venv-lint/bin/coverage' -- .agents/instructions/agent-config.instructions.md` trifft „Sonar-Gate“.

## 2. Abgleich

- [x] 2.1 `scripts/lint.sh` mit Exit 0 (Vorbild lint-grün) und `python3 scripts/check_skill_layers.py` grün.
- [x] 2.2 `COVERAGE_FILE=$(mktemp -d)/cov.data .venv-lint/bin/coverage run --rcfile=.coveragerc-skills -m unittest tests.skills.test_check_sonar_python` endet mit OK.

## Workflow follow-up

- Change archivieren und `openspec validate --specs --strict` ausführen.
