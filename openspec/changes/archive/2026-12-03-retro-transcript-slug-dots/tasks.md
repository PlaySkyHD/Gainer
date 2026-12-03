## 1. Regel
- [x] 1.1 `.agents/skills/retro/SKILL.md` Schritt 1: Slug-Halbsatz durch den Text aus dem Proposal ersetzen, Rest unverändert.
- [x] 1.2 `scripts/agent-usage.py` Docstring: Slug ersetzt `/` und `.` durch `-`.

## 2. Validierung
- [x] 2.1 Prüfen: Schritt 1 enthält „with `/` replaced by `-`“ nicht mehr und den Ersatztext wörtlich (`grep`); der nach der Regel gebildete Slug des aktuellen T3-Worktrees existiert unter `~/.claude/projects`.
- [x] 2.2 `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün.
- [x] 2.3 Change vor dem Review vor dem Push archivieren und `openspec validate --specs --strict` grün.
