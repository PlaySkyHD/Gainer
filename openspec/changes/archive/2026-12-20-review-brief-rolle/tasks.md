# Tasks

## 1. Skript, Skill und Test

- [x] 1.1 `.agents/skills/code-review/scripts/review_brief.py`: Funktion `role_section()` und Aufruf in `build_brief` direkt nach `goal_section` für alle Varianten. Prüfung: `python3 .agents/skills/code-review/scripts/review_brief.py --base origin/main --head HEAD --level low` zeigt „## Rolle“ nach „## Ziel“.
- [x] 1.2 `.agents/skills/code-review/SKILL.md` Schritt 4: ein Satz zum Abschnitt „Rolle“. Prüfung: `git grep -n 'Rolle' -- .agents/skills/code-review/SKILL.md`.
- [x] 1.3 `tests/skills/test_review_brief.py`: Abschnitt „Rolle“ direkt nach „Ziel“ in voller Runde, Merge-Nachprüfung, Fix-Nachprüfung und Rückfall.

## 2. Prüfungen

- [x] 2.1 `python3 -m unittest discover -s tests/skills -p 'test_*.py'`, `tools/openspec/openspec.sh validate review-brief-rolle --strict` und `scripts/lint.sh` grün.
