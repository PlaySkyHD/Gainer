## 1. Regel

- [x] 1.1 Test `RefineIssueFileSearchTests` in `tests/skills/test_refine_issue_file_search.py`: findet den Absatz „Prüfe den Vorschlag gegen den aktuellen Zielstand …“ in `refine-issue/SKILL.md` und prüft, dass direkt nach dessen erstem Satz die Dateinamensuche steht, mit „Im schreibenden Refinement“, „höchstens fünf“, „nacheinander“, dem Befehl `gh search issues --repo <repo> "<dateiname>" --state open`, dem Pfad bei mehrdeutigen Namen und der Einordnung (dieselbe Datei oder Spec-Anforderung, native harte Voraussetzung über link-issue-relations, sonst empfohlene Reihenfolge mit Grund) sowie das Festhalten von Dateien und Ergebnis auch ohne Treffer und „ein Suchfehler wie HTTP 403 ist kein leeres Ergebnis“. Prüfung: Test rot vor 1.2.
- [x] 1.2 `refine-issue/SKILL.md` Z. 24: nach „… nicht nur die im Issue genannte Datei.“ die Sätze zur Dateinamensuche, zur Einordnung der Treffer und zum Festhalten des Ergebnisses einfügen. Prüfung: Test aus 1.1 grün.

## 2. Validierung

- [x] 2.1 `openspec validate refine-issue-dateinamensuche --strict`, `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün.

## Workflow follow-up

- Change im selben PR archivieren und `openspec validate --specs --strict` ausführen.
