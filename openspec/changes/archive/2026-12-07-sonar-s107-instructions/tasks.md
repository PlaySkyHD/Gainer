# Tasks

## 1. Instructions ergänzen

- [x] 1.1 Im Sonar-Gate-Punkt von `.agents/instructions/backend.instructions.md` S107 (Grenze 7, private Record-Konstruktoren, Bündeln oder `With…`-Methode, PR #713, MCP-/OAuth-Ausnahmen in `sonar-backend.yml` maßgeblich) ergänzen; S3776/S3218 bleiben. Prüfung: `git diff`, `git grep -n S107 -- .agents .github/workflows/sonar-backend.yml`.
- [x] 1.2 In der Sonar-Liste von `.agents/instructions/mobile.instructions.md` einen S107-Unterpunkt (Grenze 7, benannte/optionale Argumente, Record oder Parameterobjekt, PR #713, lokaler S3776-Check prüft keine Parameterzahl) ergänzen; S3776/S3358 und Prüfbefehle bleiben. Prüfung: `git diff`, `git grep -n S107 -- .agents`.

## 2. Abgleich

- [x] 2.1 Diff fachlich prüfen: keine Änderung an Scanner, Skripten, Workflows, Signaturen oder `.claude`; `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün.
