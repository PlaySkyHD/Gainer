## 1. Instruction ergänzen

- [x] 1.1 Sonar-Liste in `.agents/instructions/agent-config.instructions.md` um `pythonsecurity:S8705`, `python:S6353`, `python:S1192` und `python:S8786`/`python:S6019` ergänzen; Prüfung: `grep -nE 'S8705|S6353|S1192|S8786' .agents/instructions/agent-config.instructions.md` zeigt vier Zeilen in der Liste unter „Sonar (`playskyhd_gainer_backend`)“
- [x] 1.2 Vorbilder auf `main` belegen; Prüfung: `git grep -n 'def resolve_commit' origin/main` und `git grep -nE '^_(HEADING|BULLET) =' origin/main -- scripts/release_app_notes.py` liefern Treffer

## 2. Prüfung

- [x] 2.1 Skill-Konfiguration bleibt gültig; Prüfung: `python3 scripts/check_skill_layers.py` und `openspec validate sonar-python-regeln-agent-skripte --strict` grün
