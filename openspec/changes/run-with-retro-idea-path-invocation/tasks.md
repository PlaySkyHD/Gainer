## 1. Regel
- [x] 1.1 `.agents/skills/run-with-retro/SKILL.md` Schritt 2: zweiten Satz durch den Satz aus dem Proposal ersetzen, Rest unverändert.

## 2. Validierung
- [x] 2.1 Prüfen: Schritt 2 enthält „führe zuerst create-idea aus“ nicht mehr und den Ersatzsatz wörtlich (`grep`).
- [x] 2.2 `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün.
- [ ] 2.3 Change vor dem Review vor dem Push archivieren und `openspec validate --specs --strict` grün.
