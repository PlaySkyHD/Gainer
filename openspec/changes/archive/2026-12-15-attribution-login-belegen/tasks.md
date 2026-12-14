# Tasks

## 1. Skill

- [x] 1.1 `.agents/skills/leaving-pr-comments/SKILL.md`: Satz zur Attribution ersetzen (Modellname plus Login aus `gh api user --jq .login`, nie aus früheren Kommentaren übernehmen; mehrere Personen im Repository) und die Fußzeile um „the verified login“ ergänzen. Prüfung: `git grep -n 'gh api user --jq .login' -- .agents/skills/leaving-pr-comments/SKILL.md` trifft, `git grep -n "user's name or GitHub login" -- .agents/skills/leaving-pr-comments/SKILL.md` trifft nicht.

## 2. Abschluss

- [x] 2.1 `python3 scripts/check_skill_layers.py`, `python3 -m unittest discover -s tests/skills -p 'test_*.py'` und `tools/openspec/node_modules/.bin/openspec validate attribution-login-belegen --strict` grün.
