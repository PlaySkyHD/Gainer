## 1. Regel

- [x] 1.1 `search-issue/SKILL.md`, Absatz „Problem, Ursache, …“: nach „Liefere vollständige Titel/Body, …“ die Form der JSON-Ausgabe nennen (`complete`, `searches[]` mit `query`, `total`, `fetched`, `complete`, `issues[]` statt `items` mit `number`, `url`, `title`, `state`, `labels`, `updatedAt`, `matchedQueries`, `body`) und das Sichten über `number`, `state` und `title`. Prüfung: `SearchOutputDocumentationTests.test_skill_names_exactly_the_output_keys` in `tests/skills/test_search_issue.py`.
- [x] 1.2 Test `SearchOutputDocumentationTests.test_skill_names_exactly_the_output_keys`: `search()` mit gemockter API aufrufen und die Schlüssel von Ergebnis, `searches`- und `issues`-Eintrag mit den Backtick-Namen im Satz vergleichen, in beide Richtungen; `items` nur als ausgeschlossener Name. Prüfung: Test rot vor 1.1, grün danach.

## 2. Validierung

- [x] 2.1 `openspec validate search-issue-ausgabeform --strict`, `python3 scripts/check_skill_layers.py` und `python3 -m unittest discover -s tests/skills -p 'test_*.py'` grün.

## Workflow follow-up

- Change im selben PR archivieren und `openspec validate --specs --strict` ausführen.
