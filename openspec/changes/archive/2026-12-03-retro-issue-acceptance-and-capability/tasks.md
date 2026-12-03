## 1. Regeln
- [x] 1.1 `.agents/skills/retro/SKILL.md`, Abschnitt „Issues“: nach **Vorschlag** die Punkte **Akzeptanzkriterien** und **Ziel-Capability** ergänzen.
- [x] 1.2 `.agents/skills/create-issue/SKILL.md`: den Satz für `agent-retro` um Akzeptanzkriterien und Ziel-Capability erweitern.

## 2. Validierung
- [x] 2.1 `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün.
- [x] 2.2 `openspec validate retro-issue-acceptance-and-capability --strict` grün; nach dem Archivieren `openspec validate --specs --strict` grün.
