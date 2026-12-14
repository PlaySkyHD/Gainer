# Tasks

## 1. Umsetzung

- [x] 1.1 `.agents/skills/refinement/SKILL.md`: nach dem Absatz „Nach Veröffentlichung jedes refineden Issues …“ die Regel zum Schließen nach belegtem already-done (Kommentar mit SHA, `--reason completed` oder `--reason "not planned"`, Rücklesen mit read-issue, Parent über complete-parent-issue, Rückgabe ohne Schreibauftrag) einfügen und `complete-parent-issue` in `direct_skills` aufnehmen. Prüfung: `git grep -n "not planned" -- .agents/skills/refinement/SKILL.md` trifft, die Datei nennt `completed`, read-issue und complete-parent-issue.
- [x] 1.2 `.agents/skills/issue-lifecycle.md`, Zeile „Refinement“: „Belegtes already-done: Beleg kommentieren und schließen (completed oder not planned), nicht in Backlog lassen.“ Prüfung: `git grep -n "not planned" -- .agents/skills/issue-lifecycle.md` trifft.
- [x] 1.3 `python3 scripts/check_skill_layers.py --write-registry` ausführen. Prüfung: `layers.json` führt `complete-parent-issue` unter `refinement`, `python3 scripts/check_skill_layers.py` grün.

## 2. Abschluss

- [x] 2.1 `python3 -m unittest discover -s tests/skills`, `scripts/lint.sh` und `tools/openspec/node_modules/.bin/openspec validate refinement-close-already-done --strict` grün.
