# Tasks

## 1. Regel in refinement-readiness

- [x] 1.1 Bullet zu Fremdwerkzeugen in `.agents/skills/refinement-readiness.md` um die zwei Sätze ergänzen; Prüfung: beide Sätze stehen im Bullet, `git grep -n "vom Implementierer zu belegen" -- .agents` findet nur das Verbot, und die genannten `gh api`-Befehle liefern für ein bekanntes Zitat Pfad und Inhalt aus `github/docs`.

## 2. Prüfungen

- [x] 2.1 `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` sind grün.
- [x] 2.2 `tools/openspec/node_modules/.bin/openspec validate refinement-unbelegtes-fremdverhalten --strict` ist grün.
