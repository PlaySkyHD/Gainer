## MODIFIED Requirements

### Requirement: Gitar-Freigabe an einer Muster-Schlussformel erkennen

`scripts/pr_wait.py` SHALL einen Code-Review-Abschnitt von `gitar-bot[bot]` mit „✅ Approved“, ohne Befundzähler und ohne Unterabschnitte als Freigabe werten, wenn sein Text mit einer Schlussformel wie „No issues found.“, „No open issues found.“, „No open findings; approved.“ oder „…, and no issues were found.“ endet. Eine Formel mit Einschränkung oder weiterem Text SHALL Handlung bleiben.

#### Scenario: Approved-Review aus PR #781
- **GIVEN** ein sonst grüner PR mit dem Gitar-Kommentar aus PR #781: „✅ Approved“, „🟡 Medium risk“, Text endet mit „…, and no issues were found.“
- **WHEN** `python3 scripts/pr_wait.py <pr> --once` läuft
- **THEN** lautet das Verdikt `ready` mit Exit 0 und der Bericht enthält `info: comment from gitar-bot[bot] needs no action (Code Review approved, no issues found)`

#### Scenario: Schlussformel mit Einschränkung
- **GIVEN** derselbe Kommentar, aber mit „…, but no issues were found.“ oder „…, and no issues were found, but a column drops.“ als Satzende
- **WHEN** `pr_wait.py` den Stand bewertet
- **THEN** lautet das Verdikt `action needed`

#### Scenario: Kleingeschriebene Formel nach einschränkendem „but“
- **GIVEN** derselbe Kommentar, dessen Satzende durch „A column drops, but“ und eine der kleingeschriebenen Formeln „no issues found.“, „no open issues found.“, „no open findings; approved.“ oder „no issues were found.“ ersetzt ist, getrennt durch Leerzeichen, Zeilenumbruch, Leerzeile, Auslassungspunkte mit Leerzeile oder „e.g. “
- **WHEN** `pr_wait.py` den Stand bewertet
- **THEN** lautet das Verdikt für jede Kombination `action needed`
