# Tasks

## 1. Review-Brief

- [x] 1.1 Test in `MergeRecheckTests`: PR löscht `own.txt`, main ändert sie, Merge löst mit `git rm`; erwartet Delta-Eintrag mit `DELETED_NOTE` und Berichtszeile mit „im Diff und Remerge-Diff geprüft“; ohne Fix rot (`python3 -m unittest tests.skills.test_review_brief`)
- [x] 1.2 `report_section` erhält die Vermerke und ergänzt die Zeile „Delta-Abdeckung“ nur bei gelöschter Delta-Datei; Test aus 1.1 grün

## 2. Prüfung

- [x] 2.1 Skill-Tests mit Coverage wie Job `lint`, `scripts/lint.sh` und `tools/openspec/node_modules/.bin/openspec validate review-brief-deleted-delta --strict` grün
