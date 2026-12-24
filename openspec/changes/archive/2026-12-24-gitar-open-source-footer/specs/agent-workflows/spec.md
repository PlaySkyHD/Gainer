## ADDED Requirements

### Requirement: Gitar-Fußzeile des Open-Source-Plans ist kein Handlungsbedarf
`scripts/pr_wait.py` SHALL im Top-Level-Kommentar von `gitar-bot[bot]` die Fußzeile „Was this helpful? React with 👍 / 👎 | Powered by [Gitar](https://gitar.ai) — free for open source“ als harmlos werten, wenn sie genau diesem Wortlaut entspricht. Eine geänderte Fußzeile und jeder offene Befund SHALL Handlung bleiben.

#### Scenario: Freigabe mit der Fußzeile
- **GIVEN** ein sonst grüner PR mit dem Gitar-Kommentar aus PR #1183: Monatslimit-Hinweis, „✅ Approved“ ohne offene Befunde und die Fußzeile
- **WHEN** `python3 scripts/pr_wait.py <pr> --once` läuft
- **THEN** lautet das Verdikt `ready` mit Exit 0 und die Info-Zeile nennt `Code Review approved, no issues found`

#### Scenario: Geänderte Fußzeile
- **GIVEN** derselbe Kommentar mit Zusatztext in der Fußzeile oder einem Link auf eine andere Domain
- **WHEN** `pr_wait.py` den Stand bewertet
- **THEN** lautet das Verdikt `action needed`

#### Scenario: Offener Befund mit der Fußzeile
- **GIVEN** derselbe Kommentar mit einem Review-Abschnitt mit offenem Befund
- **WHEN** `pr_wait.py` den Stand bewertet
- **THEN** lautet das Verdikt `action needed`
