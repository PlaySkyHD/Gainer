## 1. Retro-Skill

- [x] 1.1 In `.agents/skills/retro/SKILL.md`, Schritt 4, direkt nach dem Punkt „When the Vorschlag changes a script, command, workflow step or convention, …“ den Punkt zur Prüfung gegen den geregelten Bestand ergänzen; Prüfung: `grep -n -A1 "every other place" .agents/skills/retro/SKILL.md` zeigt den bestehenden Punkt unverändert und direkt danach den neuen Punkt.
- [x] 1.2 Skill-Graph unverändert; Prüfung: `python3 scripts/check_skill_layers.py` grün und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün.

## 2. Spec

- [x] 2.1 Change validieren; Prüfung: `tools/openspec/node_modules/.bin/openspec validate retro-regel-gegen-geregelten-code --strict` grün.
