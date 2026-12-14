# Tasks

## 1. set_issue_status.py

- [x] 1.1 Regressionstests in `tests/skills/test_set_issue_status.py` für die Fälle a–f aus #976: offener PR ohne gemergten blockiert ohne Mutation; offener und gemergter PR erlaubt; `allow_unmerged=True` erlaubt; kein PR erlaubt; Not planned bei offenem PR erlaubt; `hasNextPage` bei den PRs ergibt `ValueError` nur für das geprüfte Done ohne sichtbaren gemergten PR, nicht für Not planned, `--allow-unmerged`, In progress, bereits gesetztes Done oder das Kontrolllesen. Dazu CLI-Exit 2 bei offenem PR und Exit 0 mit `--allow-unmerged`. Vor dem Fix rot beobachten
- [x] 1.2 `QUERY` um `closedByPullRequestsReferences(first:20,includeClosedPrs:true)` mit `pageInfo.hasNextPage` erweitern, `check_transition` für Kategorie `completed` prüfen lassen, Flag `--allow-unmerged` bis `set_issue_status(…, allow_unmerged=False)` durchreichen

## 2. SKILL.md

- [x] 2.1 `set-issue-status/SKILL.md`: Exit-2-Liste um Done bei offenem, nicht gemergtem schließend verknüpftem PR ergänzen, `--allow-unmerged` in den Satz zu `--allow-reopen` und `--allow-downgrade` aufnehmen, Rückfallabfrage um `closedByPullRequestsReferences` und die Regel vor Done ergänzen; `python3 scripts/check_skill_layers.py` grün

## 3. Prüfung

- [x] 3.1 `python3 -m unittest discover -s tests/skills -p 'test_set_issue_status.py'` grün, neue Zeilen per Coverage abgedeckt, `scripts/lint.sh` und `tools/openspec/node_modules/.bin/openspec validate set-issue-status-unmerged-pr-guard --strict` grün
