## 1. Tests

- [x] 1.1 In `tests/skills/test_review_brief.py` Tests ergänzen: mit `--issue` steht „## Akzeptanzkriterien“ direkt nach „Rolle“ mit `gh issue view <n> --json body,comments` und die Berichtszeile je Kriterium; ohne `--issue` fehlen beide; gültige `--fix-of`- und `--merge-of`-Nachprüfung nennen die Delta-Einschränkung; Rückfall auf die volle Runde nennt den vollen Text. Vor dem Fix rot beobachten.

## 2. Umsetzung

- [x] 2.1 `review_brief.py`: Abschnitt „Akzeptanzkriterien“ nach `role_section()` in `build_brief` und Berichtszeile in `report_section`, nur mit `--issue`. Tests grün.
- [x] 2.2 `.agents/instructions/code-review.instructions.md`, „Was ein Befund ist“: Zeile zum nicht oder teilweise erfüllten Akzeptanzkriterium (Schweregrad Wichtig). Prüfung: `git grep -n 'Akzeptanzkriterium' -- .agents/instructions/code-review.instructions.md`.

## 3. Abschluss

- [x] 3.1 `python3 -m coverage run --rcfile=.coveragerc-skills -m unittest tests/skills/test_review_brief.py` grün mit Coverage der neuen Zeilen, `tools/openspec/openspec.sh validate review-brief-acceptance --strict` grün.
