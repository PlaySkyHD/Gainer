# Tasks

## 1. read_issue.py

- [x] 1.1 `createdAt` je Kommentar ergänzen; Test in `IssueReaderTests` prüft Feldreihenfolge und unverändertes Einzel-JSON.
- [x] 1.2 Mehrere Issues als Positionsargumente und `--format {json,text}` umsetzen; Tests für Textformat (Kopfzeile, Body ohne Escapes, Kommentarzeile) und mehrere Issues in beiden Formaten.
- [x] 1.3 Alle Issues vor der Ausgabe lesen und bei einem Fehler stdout leer lassen; Test mit zweitem, scheiterndem Issue prüft leeres stdout, stderr-Meldung und Exit 1.

## 2. Skill und Prüfungen

- [x] 2.1 `read-issue/SKILL.md`: Satz zu `--format text` (auch mehrere Nummern) zum Lesen und `json` zur Weiterverarbeitung; `python3 scripts/check_skill_layers.py` grün.
- [x] 2.2 Skill-Tests mit Coverage, `scripts/lint.sh` und `openspec validate read-issue-text-format --strict` grün; Live-Aufruf `read_issue.py 850 963 --repo PlaySkyHD/Gainer --format text` zeigt Kopfzeilen und Bodies ohne Escapes.
