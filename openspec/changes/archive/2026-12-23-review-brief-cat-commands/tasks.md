# Tasks

## 1. Lesebefehle im Brief

- [x] 1.1 Tests in `tests/skills/test_review_brief.py` zuerst (vor der Umsetzung rot): Aufteilung an der Grenze mit eigens angelegten Dateien, Einzeldatei über der Grenze allein, Pfad mit Leerzeichen, fehlende `AGENTS.md`, Fix-Nachprüfung mit allen und Merge-Nachprüfung mit und ohne von main geänderten Pflichtpfad. `test_rules_section_requires_active_read` anpassen.
- [x] 1.2 `rules_section` und den Einleitungstext in `review_brief.py` ändern, Grenze als benannte Konstante. Prüfung: Tests aus 1.1 grün.

## 2. Prüfungen

- [x] 2.1 `python3 -m unittest discover -s tests/skills`, `scripts/lint.sh` und `openspec validate review-brief-cat-commands --strict` grün.
- [x] 2.2 Brief für den eigenen Diff erzeugen und die ausgegebenen Befehle ausführen: keine gekürzte Ausgabe.
