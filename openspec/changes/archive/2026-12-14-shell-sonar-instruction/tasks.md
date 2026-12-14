# Tasks

## 1. Tests und Instruction

- [x] 1.1 Test in `tests/skills/test_review_brief.py`: `frontmatter_paths` liefert für `shell.instructions.md` genau `["**/*.sh"]`; `required_instructions` enthält sie für `deploy/scripts/restore.sh`, nicht für `src/Gainer.Api/Program.cs`. Den relativen Symlink `.claude/rules/shell.md` prüft der bestehende Test `test_real_instructions_have_globs_or_none_and_a_rules_symlink` für jede Instruction. Wortlaut (Regel-IDs, Verweise) bekommt nach `testing.instructions.md` keinen Test, sondern die `git grep`-Prüfung in 1.3. Prüfung: vor 1.2 rot (Datei fehlt)
- [x] 1.2 `.agents/instructions/shell.instructions.md` anlegen und `ln -s ../../.agents/instructions/shell.instructions.md .claude/rules/shell.md`; Prüfung: `readlink .claude/rules/shell.md`
- [x] 1.3 `agent-config.instructions.md`: Shell-Punkt der Sonar-Liste durch Verweis ersetzen; `repository.instructions.md`: Sonar-Satz um Verweis ergänzen; Prüfung: Tests aus 1.1 grün, `git grep -n 'shell:S' -- .agents/instructions` trifft nur `shell.instructions.md` (alle fünf Regel-IDs), `git grep -n 'shell.instructions.md' -- .agents/instructions` trifft agent-config und repository

## 2. Prüfungen

- [x] 2.1 `coverage run --rcfile=.coveragerc-skills -m unittest discover -s tests/skills -p 'test_*.py'` mit `COVERAGE_FILE` im Temp-Verzeichnis grün, `coverage report` über `fail_under`
- [x] 2.2 `scripts/lint.sh` grün (enthält `check_skill_layers.py`); `tools/openspec/node_modules/.bin/openspec validate shell-sonar-instruction --strict` grün
