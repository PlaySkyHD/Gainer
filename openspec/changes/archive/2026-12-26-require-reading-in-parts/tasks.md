# Tasks

## 1. Lesevorgabe im Brief

- [x] 1.1 Tests für volle Runde, Fix- und Merge-Nachprüfung in `tests/skills/test_review_brief.py`, rot vor der Änderung. Prüfung: `python3 -m unittest tests.skills.test_review_brief`.
- [x] 1.2 `REREAD` und `read_in_parts` in `review_brief.py`, Aufrufe in `scope_section`, `fix_section` und `merge_section`. Prüfung: Tests aus 1.1 grün, `test_rules_section_requires_active_read` unverändert grün.

## 2. Prüfungen

- [x] 2.1 `python3 -m unittest discover -s tests/skills`, `scripts/lint.sh` und `openspec validate require-reading-in-parts --strict` ohne neue Befunde.
