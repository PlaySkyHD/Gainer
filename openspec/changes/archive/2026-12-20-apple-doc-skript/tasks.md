# Tasks

## 1. Skript

- [x] 1.1 `scripts/apple_doc.py` mit Abruf (Timeout, begrenzte Wiederholung), Textleser, Abschnitten, `--grep` und 404-Weg (Exit 2); Prüfung: `tests/skills/test_apple_doc.py`
- [x] 1.2 Gekürzte JSON-Fixtures unter `tests/skills/fixtures/apple_doc/` und Tests: Plattform und `possibleValues`, verschachtelter Text als String und Liste, `properties` mit Pflichtfeld und Attributen, 404-Weg, Wiederholung und Abbruch, `--grep`; Prüfung: `python3 -m unittest discover -s tests/skills -p 'test_*.py'`
- [x] 1.3 Netzlauf `python3 scripts/apple_doc.py bundleresources/information-property-list/wkbackgroundmodes` nennt `workout-processing` und watchOS 3.0

## 2. Regeln

- [x] 2.1 `.agents/skills/refinement-readiness.md` verweist auf das Skript statt `curl` und behält die Pfadregeln aus #839; Prüfung: `git grep -n 'apple_doc.py' -- .agents/skills/refinement-readiness.md`
- [x] 2.2 `scripts/lint.sh` und `openspec validate apple-doc-skript --strict` grün
