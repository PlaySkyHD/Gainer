## 1. Regel
- [x] 1.1 `.agents/skills/implement-issue/SKILL.md` Schritt 2: nach „Prüfe Scope und `openspec validate <change> --strict`.“ den Hinweis aus dem Proposal ergänzen, Rest unverändert.

## 2. Validierung
- [x] 2.1 `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün.
- [x] 2.2 Change vor dem Review vor dem Push archivieren und `openspec validate --specs --strict` grün.
