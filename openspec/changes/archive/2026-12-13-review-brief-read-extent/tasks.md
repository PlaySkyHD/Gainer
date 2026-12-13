# Tasks

## 1. Skript und Tests

- [x] 1.1 Tests in `tests/skills/test_review_brief.py` über `main(argv)`: Hauptspec mit Spec-Vermerk neben kleiner Datei ohne Vermerk (AK 1), 1.500/1.499 Zeilen und Binärdatei über der Schwelle (AK 2), gelöschte Hauptspec und große Datei nur mit Löschvermerk (AK 3), Berichtsformat und Lesesatz (AK 4), Delta-Eintrag der Merge-Nachprüfung mit Vermerk; Prüfung: neue Tests ohne Skriptänderung rot (`python3 -m unittest tests/skills/test_review_brief.py`)
- [x] 1.2 `review_brief.py`: `LARGE_FILE_LINES`, Zeilenzahl/Binärstatus per `git cat-file --batch` über stdin, `read_extent`, Vermerke im Review- und Delta-Scope, ergänzte Lesesätze, Berichtsformat; Prüfung: `python3 -m unittest tests/skills/test_review_brief.py` grün

## 2. Regeltexte

- [x] 2.1 `.agents/skills/code-review/SKILL.md` („Liefere …“) und `.agents/skills/pr-delivery/references/merge-gate.md` („Keine abgeschnittene Review-Abdeckung“) um die Gültigkeit des Spec-/Hunk-Umfangs ergänzen; Prüfung: `git grep -n 'Spec- oder Hunk-Umfang' -- .agents/skills` trifft beide Dateien, `python3 scripts/check_skill_layers.py` grün

## 3. Prüfungen

- [x] 3.1 `coverage run --rcfile=.coveragerc-skills -m unittest discover -s tests/skills -p 'test_*.py'` mit `COVERAGE_FILE` im Temp-Verzeichnis grün, neue Zeilen in `review_brief.py` abgedeckt, `coverage report` über `fail_under`
- [x] 3.2 `scripts/lint.sh` grün; `tools/openspec/node_modules/.bin/openspec validate review-brief-read-extent --strict` grün
- [x] 3.3 Stichprobe: `review_brief.py` für einen gemergten PR mit archivierter Spec (Basis = erster Elternteil, Head = Merge-Commit) zeigt den Spec-Vermerk an der Hauptspec
