## 1. Regel
- [x] 1.1 `.agents/skills/pr-delivery/SKILL.md` Schritt 3: nach dem ersten Satz die Übernahmeregel für das Review vor dem Push einfügen, Rest unverändert.

## 2. Validierung
- [x] 2.1 `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün.
- [x] 2.2 Change vor dem Review vor dem Push archivieren und `openspec validate --specs --strict` grün.
