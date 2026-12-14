# Tasks

## 1. Designphase

- [x] 1.1 `.agents/skills/refinement-readiness.md`: Sätze A, D, E und Punkte B, C im Abschnitt „Designphase im Refinement“ ergänzen.
- [x] 1.2 Akzeptanz-`git grep` nach `rest-api-description`, `author_association`, `Test-NuGetLicenses`, `testing.instructions.md` und `500` trifft je die neue Stelle; der Befehl aus A findet „top-level review comment“.
- [x] 1.3 `python3 scripts/check_skill_layers.py`, `python3 -m unittest discover -s tests/skills` und `scripts/lint.sh` grün.

## 2. Spec

- [x] 2.1 `openspec validate readiness-design-checks --strict` und nach dem Archiv `openspec validate --specs --strict` mit der gepinnten CLI grün; keine Anforderung über 500 Zeichen.
