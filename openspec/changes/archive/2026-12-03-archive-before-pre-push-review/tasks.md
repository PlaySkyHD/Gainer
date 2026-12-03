## 1. Regel
- [x] 1.1 `implement-issue`: Implementierungs-Commit, danach Archivierung samt Sync als eigener Commit und `validate --specs --strict` vor dem Review vor dem Push; Rücknahme per `git revert` bei Nacharbeit an Planungsinhalten, reine Codekorrekturen ohne Rücknahme; alten Satz zur Nacharbeit ersetzen.
- [x] 1.2 `pr-delivery` Schritt 1 prüft Archivierung und Sync und holt sie andernfalls nach; Schritt 2 übernimmt vorhandene Commits; `deliver-issue` Schritt 5 angleichen.

## 2. Validierung
- [x] 2.1 `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills` grün.
- [x] 2.2 Change vor dem Review vor dem Push archivieren und `openspec validate --specs --strict` grün.
