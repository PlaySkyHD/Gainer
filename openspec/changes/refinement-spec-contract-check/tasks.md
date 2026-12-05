# Tasks

## 1. Regeltext

- [x] 1.1 `.agents/skills/refine-issue/SKILL.md`: Spec-Abgleich nach „Fehlen sie …“ und vor „Bei Bugs …“ einfügen. Prüfung: Fälle 1–4 aus `design.md` gegen den Regeltext und die Specs auf `68acde19` und aktuellem main gelesen; `python3 scripts/check_skill_layers.py` grün.
- [x] 1.2 Delta `agent-workflows` mit erhaltenen Szenarien. Prüfung: `openspec validate refinement-spec-contract-check --strict` grün; nach Archivierung `openspec validate --specs --strict` grün.
