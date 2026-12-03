## 1. Regel

- [x] 1.1 `.agents/skills/retro/SKILL.md`, Schritt 4: Punkt zum Abgleich mit anderen Beschreibungen nach „Read the section the Vorschlag goes into …“ ergänzen.

## 2. Prüfung

- [x] 2.1 Belegen, dass die genannten Befehle die Stellen aus #580/#581 finden (`git grep -n pr_wait origin/main -- .agents/skills/create-pull-request`, `git grep -n -- --update-goldens ddcd785a -- apps/mobile/README.md` (Basis vor #585)).
- [x] 2.2 `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün; Change archivieren, `openspec validate --specs --strict` grün.
