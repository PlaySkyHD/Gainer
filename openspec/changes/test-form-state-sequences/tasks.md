# Tasks

## 1. Regeln aufnehmen

- [x] 1.1 In `.agents/instructions/testing.instructions.md`, Abschnitt „Bevorzugt“, den Regelpunkt direkt nach „Property-Tests für Rechnungen, …“ einfügen. Prüfung: `git grep -n 'measurements_draft_oracle.dart' -- .agents/instructions/testing.instructions.md` liefert genau eine Zeile in diesem Abschnitt.
- [x] 1.2 In `.agents/skills/code-review/SKILL.md` den Satz zum systematischen Test direkt nach „Nennt ein Reviewer eine gemeinsame Wurzel, prüft er diese zuerst.“ einfügen. Prüfung: `git grep -n 'in der schon eine frühere Runde einen Fehler fand' -- .agents/skills/code-review/SKILL.md` liefert genau eine Zeile; der Link auf `testing.instructions.md` löst auf.

## 2. Prüfungen

- [x] 2.1 `git diff --name-only origin/main` nennt nur die beiden Regeldateien und `openspec/`.
- [x] 2.2 `python3 scripts/check_skill_layers.py` und `openspec validate test-form-state-sequences --strict` grün, `scripts/lint.sh` und `python3 -m unittest discover -s tests/skills` ohne neue Befunde.
