## 1. Regel
- [x] 1.1 `.agents/skills/run-with-retro/SKILL.md` Schritt 2: ersten Satz durch die Aufrufregel aus dem Proposal ersetzen, Rest unverändert.

## 2. Validierung
- [x] 2.1 `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün.
- [ ] 2.2 Change vor dem Review vor dem Push archivieren und `openspec validate --specs --strict` grün.
