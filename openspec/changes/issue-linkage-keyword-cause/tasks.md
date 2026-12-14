# Tasks

## 1. issue_linkage.py

- [x] 1.1 Regressionstest in `tests/skills/test_issue_linkage.py`: gefilterte Liste ohne, ungefilterte mit dem Issue; `link()` wirft `ValueError` mit `Issue: #7`, `main()` endet mit Exit 1 und derselben Meldung; ohne Treffer bleibt die bisherige Meldung. Vor dem Fix rot beobachten
- [x] 1.2 `QUERY` mit `$userLinkedOnly: Boolean!`, `manual_links` mit `true`, neue Hilfsfunktion `closing_links` mit `false`; `link()` nennt bei Keyword-Treffer die Ursache und `Issue: #<n>` als Ersatz

## 2. Prüfung

- [x] 2.1 `python3 -m unittest tests/skills/test_issue_linkage.py tests/skills/test_issue_linkage_workflow.py` grün, neue Zeilen per Coverage abgedeckt, `scripts/lint.sh` und `tools/openspec/node_modules/.bin/openspec validate issue-linkage-keyword-cause --strict` grün
