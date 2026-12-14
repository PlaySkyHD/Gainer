# Tasks

## 1. Regeltext

- [x] 1.1 `code-review/SKILL.md` Schritt 6: Zeitpunkt (direkt nach der Triage jeder Runde), Inhalt (Befunde und Antworten), Dateiname `review-<issue>-prior.md` bzw. `review-<branch>-prior.md` (`/` im Branchnamen als `-`), Ort (Temp-Verzeichnis nach `tempfile.gettempdir()`) und Anhängen je Runde ergänzen; Prüfung: `git grep -n "review-<issue>-prior.md" -- .agents/skills/code-review/SKILL.md` trifft Schritt 6, `python3 scripts/check_skill_layers.py` grün

## 2. Prüfungen

- [x] 2.1 Eine nach der neuen Regel angelegte Datei `review-914-prior.md` im Temp-Verzeichnis liest `review_brief.py --base origin/main --head HEAD --level low --prior "$(python3 -c 'import tempfile; print(tempfile.gettempdir())')/review-914-prior.md"` ohne Fehler, ihr Inhalt erscheint unter „Bisherige Befunde und Antworten“
- [x] 2.2 `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün; `tools/openspec/node_modules/.bin/openspec validate review-prior-file-each-round --strict` grün
