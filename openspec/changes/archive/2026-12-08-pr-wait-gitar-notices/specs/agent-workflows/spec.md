## ADDED Requirements

### Requirement: Gitar-Nutzungshinweise sind kein Handlungsbedarf

`scripts/pr_wait.py` SHALL im Top-Level-Kommentar von `gitar-bot[bot]` außerhalb der Abschnitte den Hochvolumen-Hinweis und den Trial-Hinweis samt ihren Markern `> [!NOTE]`, `> [!IMPORTANT]` und `---` als harmlos werten, wenn ihr Text bis auf Datum, Tageszahl und Link-Parameter dem bekannten Wortlaut entspricht. Jeder andere Text und jeder offene Befund SHALL Handlung bleiben.

#### Scenario: Approved-Review mit Hinweisen aus PR #769
- **GIVEN** ein sonst grüner PR mit dem Gitar-Kommentar aus PR #769: „✅ Approved“, „No issues found.“, Hochvolumen- und Trial-Hinweis
- **WHEN** `python3 scripts/pr_wait.py <pr> --once` läuft
- **THEN** lautet das Verdikt `ready` mit Exit 0 und der Bericht enthält `info: comment from gitar-bot[bot] needs no action`

#### Scenario: Geänderter Hinweistext
- **GIVEN** derselbe Kommentar, aber mit zusätzlichem Satz in der Trial-Zeile, einer anderen Domain im Upgrade-Link, anderem Text in der Hochvolumen-Zeile oder einer unbekannten Zeile nach `> [!IMPORTANT]`
- **WHEN** `pr_wait.py` den Stand bewertet
- **THEN** lautet das Verdikt `action needed`

#### Scenario: Offener Befund trotz Hinweisen
- **GIVEN** ein Gitar-Kommentar mit denselben Hinweisblöcken und einem Review-Abschnitt mit offenem Befund
- **WHEN** `pr_wait.py` den Stand bewertet
- **THEN** lautet das Verdikt `action needed`
