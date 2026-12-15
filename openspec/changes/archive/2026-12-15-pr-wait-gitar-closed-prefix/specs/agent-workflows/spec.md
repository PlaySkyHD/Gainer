## ADDED Requirements

### Requirement: PR-Watch wertet Gitar-Befunde mit „Closed:“ als erledigt
`scripts/pr_wait.py` SHALL im Code-Review-Abschnitt von `gitar-bot[bot]` mit „✅ Approved“ und Zähler „<N> closed / <N> findings“ einen verschachtelten Befund als erledigt werten, wenn seine Summary mit „✅“ oder mit „Closed: “ beginnt. Ein Befund ohne eines dieser Präfixe SHALL den Kommentar als Handlung halten.

#### Scenario: Genehmigte Zusammenfassung mit „Closed:“-Befund
- **GIVEN** Gitars Zusammenfassung aus PR #1040 mit „✅ Approved“, „1 closed / 1 findings“ und dem inneren Befund `Closed: <b>Quality:</b> …`, alle Checks grün
- **WHEN** der Helfer den PR ohne `--since` prüft
- **THEN** meldet er den Kommentar als Info „Code Review approved, all 1 findings closed“ und endet mit Exit 0

#### Scenario: Befund ohne bekanntes Präfix
- **GIVEN** dieselbe Zusammenfassung, deren innerer Befund weder mit „✅“ noch mit „Closed: “ beginnt
- **WHEN** der Helfer den PR prüft
- **THEN** meldet er den Kommentar als Handlung
