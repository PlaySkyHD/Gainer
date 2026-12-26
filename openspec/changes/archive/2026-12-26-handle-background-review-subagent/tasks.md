# Tasks

## 1. Regeln aufnehmen

- [x] 1.1 In `.agents/skills/code-review/SKILL.md` Schritt 2 den Weg bei einem Hintergrundstart ergänzen, getrennt für Läufe mit und ohne eigenen Thread. Prüfung: `git grep -n 'Startet das Werkzeug ihn trotzdem im Hintergrund' -- .agents/skills/code-review/SKILL.md` liefert genau einen Treffer.
- [x] 1.2 In `.agents/skills/deliver-issues/SKILL.md` Brief-Satz und Punkt „Kein Ersatzagent …“ auf die Regel verweisen lassen. Prüfung: `git grep -n 'code-review Schritt 2' -- .agents/skills/deliver-issues/SKILL.md` trifft beide Stellen.

## 2. Prüfungen

- [x] 2.1 `git diff --name-only origin/main` nennt nur die beiden Skill-Dateien und `openspec/`.
- [x] 2.2 `python3 scripts/check_skill_layers.py` und `openspec validate handle-background-review-subagent --strict` grün, `scripts/lint.sh` und `python3 -m unittest discover -s tests/skills` ohne neue Befunde.
