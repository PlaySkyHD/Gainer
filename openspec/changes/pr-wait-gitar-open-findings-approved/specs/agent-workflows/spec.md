## ADDED Requirements

### Requirement: Gitar-Freigabe „No open findings; approved.“ ist kein Handlungsbedarf

`scripts/pr_wait.py` SHALL einen Code-Review-Abschnitt von `gitar-bot[bot]` mit „✅ Approved“, ohne Befundzähler und ohne Unterabschnitte als Freigabe werten, wenn sein Text genau mit „No open findings; approved.“ endet. Steht die Formulierung nur mitten im Satz oder folgt weiterer Text, SHALL der Kommentar Handlung bleiben.

#### Scenario: Approved-Review aus PR #779
- **GIVEN** ein sonst grüner PR mit dem Gitar-Kommentar aus PR #779: „✅ Approved“, „🟡 Medium risk“, Text endet mit „No open findings; approved.“, Hochvolumen- und Trial-Hinweis
- **WHEN** `python3 scripts/pr_wait.py <pr> --once` läuft
- **THEN** lautet das Verdikt `ready` mit Exit 0 und der Bericht enthält `info: comment from gitar-bot[bot] needs no action (Code Review approved, no issues found)`

#### Scenario: Formulierung mitten im Satz
- **GIVEN** derselbe Kommentar, aber mit „No open findings; approved, but a column drops.“ statt des Satzendes
- **WHEN** `pr_wait.py` den Stand bewertet
- **THEN** lautet das Verdikt `action needed`
