## 1. Retro-Skill

- [x] 1.1 In `.agents/skills/retro/SKILL.md`, Schritt 4, nach dem Punkt „Check every number, threshold, path, command and API name …“ den Punkt zum Fremdwerkzeug-Verhalten mit Verweis auf `../refinement-readiness.md` ergänzen; Prüfung: `grep -n "refinement-readiness.md" .agents/skills/retro/SKILL.md` zeigt den Punkt in Schritt 4.
- [x] 1.2 Skill-Graph unverändert; Prüfung: `python3 scripts/check_skill_layers.py` grün und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün.

## 2. Spec

- [x] 2.1 Change validieren; Prüfung: `tools/openspec/node_modules/.bin/openspec validate retro-fremdwerkzeug-beleg --strict` grün.
