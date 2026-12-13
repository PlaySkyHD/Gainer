# Tasks

## 1. Retro-Prüfliste

- [x] 1.1 In `.agents/skills/retro/SKILL.md` Schritt 4 nach „Put a rule in one file …“ den Prüfpunkt zu `layers.json`/`calls` einfügen (beide Fälle, Abhängigkeitsregel, Ausweg Referenzdatei, Einordnungsverweis ist kein Aufruf). Prüfung: `git grep -n "layers.json" -- .agents/skills/retro/SKILL.md` trifft den Punkt.

## 2. Prüfungen

- [x] 2.1 `python3 scripts/check_skill_layers.py`, `scripts/lint.sh` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün.
- [x] 2.2 `openspec validate retro-checks-skill-layers --strict` grün; nach Archiv `openspec validate --specs --strict` grün.
