## MODIFIED Requirements

### Requirement: Deutsche und vorangestellte Gitar-Schlussformeln erkennen
`scripts/pr_wait.py` SHALL einen Code-Review-Abschnitt von `gitar-bot[bot]` mit „✅ Approved“, ohne Befundzähler und ohne Unterabschnitte auch als Freigabe werten, wenn sein Text mit einer beobachteten deutschen Schlussformel oder einer Formel mit Präfix wie „Approved; “ oder „Freigegeben; “ endet, als eigener Satz oder Absatz mit großem Anfangsbuchstaben. Einschränkung, kleingeschriebener Satzanfang, fremdes Präfix oder weiterer Text SHALL Handlung bleiben.

#### Scenario: Deutsche Freigabe aus PR #852
- **GIVEN** ein sonst grüner PR mit dem Gitar-Kommentar aus PR #852: „✅ Approved“, „🟡 Medium risk“, Text endet mit „Keine offenen Befunde.“
- **WHEN** `python3 scripts/pr_wait.py <pr> --once` läuft
- **THEN** lautet das Verdikt `ready` mit Exit 0 und der Bericht enthält `info: comment from gitar-bot[bot] needs no action (Code Review approved, no issues found)`

#### Scenario: Formel mit Präfix
- **GIVEN** ein sonst grüner PR mit einem Gitar-Kommentar, dessen Text mit „Freigegeben; es wurden keine offenen Probleme gefunden.“ (PR #929), „Approved; no issues were found.“ (PR #885) oder „Approved; no open findings.“ (PR #982) endet
- **WHEN** `pr_wait.py` den Stand bewertet
- **THEN** lautet das Verdikt `ready`

#### Scenario: Einschränkung oder kleingeschriebener Satzanfang
- **GIVEN** derselbe Kommentar, dessen Satzende „Die Spalte fällt weg, aber keine offenen Befunde.“ lautet oder dessen Formel nach einem Punkt kleingeschrieben beginnt, etwa „Text. keine offenen Befunde.“
- **WHEN** `pr_wait.py` den Stand bewertet
- **THEN** lautet das Verdikt `action needed`

#### Scenario: Freigabe als Zusatz oder vorangestellter Teilsatz
- **GIVEN** ein sonst grüner PR mit einem Gitar-Kommentar, dessen Text mit „Keine offenen Findings; freigegeben.“ (PR #1235), „Keine offenen Findings; der Change ist freigegeben.“ (PR #1238) oder „Die Änderung wurde genehmigt; es wurden keine offenen Probleme gefunden.“ (PR #1239) endet
- **WHEN** `pr_wait.py` den Stand bewertet
- **THEN** lautet das Verdikt `ready`

#### Scenario: Verneinte oder eingeschränkte Freigabe und fremder Teilsatz
- **GIVEN** derselbe Kommentar, dessen Text mit „Keine offenen Findings; nicht freigegeben.“, „Keine offenen Findings; freigegeben mit Vorbehalt.“ oder „Zwei Probleme offen; es wurden keine offenen Probleme gefunden.“ endet
- **WHEN** `pr_wait.py` den Stand bewertet
- **THEN** lautet das Verdikt `action needed`
