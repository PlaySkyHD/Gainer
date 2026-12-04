## 1. Instruction ergänzen

- [x] 1.1 Sonar-Liste in `.agents/instructions/agent-config.instructions.md` direkt nach der Zeile zu `pythonsecurity:S8705` um `pythonsecurity:S8707` ergänzen; Prüfung: `grep -n 'S8707' .agents/instructions/agent-config.instructions.md` zeigt die Zeile in der Liste unter „Sonar (`playskyhd_gainer_backend`)“
- [x] 1.2 Vorbild auf `main` belegen; Prüfung: `git grep -n 'def safe_path' origin/main -- .agents/skills/refinement/scripts/publish_issue_body.py` liefert einen Treffer

## 2. Prüfung

- [x] 2.1 Skill-Konfiguration und Change bleiben gültig; Prüfung: `python3 scripts/check_skill_layers.py` und `openspec validate sonar-s8707-regel-agent-skripte --strict` grün
