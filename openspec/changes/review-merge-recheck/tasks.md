# Tasks

## 1. Skript und Tests

- [x] 1.1 Tests in `tests/skills/test_review_brief.py` über `main(argv)`: reine Merge-Nachprüfung, Anhänge-Konflikt in einer Hauptspec (Delta = Spec-Datei über a und b), Main-Änderung in einer PR-Datei ohne Konflikt (Delta über b), Binärdatei mit anderem Inhalt (Delta über c), Merge mit Zusatzänderung (Delta über a), Fix-Commit nach Merge und Merge eines Nicht-main-Commits (volle Runde mit Grund), abweichende Dateiliste (volle Runde mit Grund), `--merge-of` ohne `--prior` (Exit 1); Prüfung: die neuen Tests sind ohne Skriptänderung rot (`python3 -m unittest tests/skills/test_review_brief.py`)
- [x] 1.2 `review_brief.py`: Option `--merge-of`, Voraussetzungen, Delta-Scope (a/b/c), Abschnitte „Merge-Nachprüfung“ und „Merge-Nachprüfung nicht möglich: <Grund>“, Vermerke an Pflichtpfaden, Berichtsformat; Revisionen nur über `resolve_commit`, git-Aufrufe über `git`; Prüfung: `python3 -m unittest tests/skills/test_review_brief.py` grün

## 2. Regeltexte

- [x] 2.1 `.agents/skills/code-review/SKILL.md`: Schritt 4 nennt `--merge-of`, Abdeckungsregel nennt die Ausnahme Merge-Nachprüfung; `pr-delivery/SKILL.md` Schritt 5, `pr-delivery/references/merge-gate.md` und `batch-delivery.md` nennen die Merge-Nachprüfung; Prüfung: `git grep -n 'Merge-Nachprüfung' -- .agents/skills` trifft alle vier Dateien, `python3 scripts/check_skill_layers.py` grün

## 3. Prüfungen

- [x] 3.1 `coverage run --rcfile=.coveragerc-skills -m unittest discover -s tests/skills -p 'test_*.py'` mit `COVERAGE_FILE` im Temp-Verzeichnis grün, neue Zeilen in `review_brief.py` abgedeckt, `coverage report` über `fail_under`
- [x] 3.2 `scripts/lint.sh` grün; `tools/openspec/node_modules/.bin/openspec validate review-merge-recheck --strict` grün
