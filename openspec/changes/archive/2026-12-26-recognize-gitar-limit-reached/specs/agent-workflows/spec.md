## MODIFIED Requirements

### Requirement: Gitar-Nutzungshinweise ohne Review sind Info

Der PR-Watch-Helfer SHALL einen Top-Level-Kommentar von `gitar-bot[bot]` ohne CI-Analyse und Review als Info mit Grund melden, wenn er den Free-Plan-Hinweis oder einen Monatslimit-Hinweis (Limit nahe oder erreicht) enthält und alles Übrige bekannt und harmlos ist. Der Hinweis SHALL bis auf Link-Parameter beziehungsweise Datum dem bekannten Wortlaut entsprechen und zählt nicht als Review. Jeder andere Text und jeder offene Befund SHALL Handlung bleiben.

#### Scenario: Nur Free-Plan-Hinweis
- **GIVEN** ein sonst grüner PR mit dem Gitar-Kommentar aus PR #1157: Free-Plan-Hinweis und Fußzeile
- **WHEN** `python3 scripts/pr_wait.py <pr> --once` läuft
- **THEN** lautet das Verdikt `ready` mit Exit 0, die Info-Zeile nennt `free plan notice, no review` und der Bericht empfiehlt kein `--since`

#### Scenario: Monatslimit-Hinweis mit neutraler Verification
- **GIVEN** ein sonst grüner PR mit dem Gitar-Kommentar aus PR #1155: Monatslimit-Hinweis und Verification mit „No rules evaluated“ und „Not enabled“ für „Functional validation“ und „Auto-approval“
- **WHEN** `python3 scripts/pr_wait.py <pr> --once` läuft
- **THEN** lautet das Verdikt `ready` mit Exit 0, die Info-Zeile nennt `monthly review limit notice, no review` und der Bericht empfiehlt kein `--since`

#### Scenario: Monatslimit erreicht
- **GIVEN** ein sonst grüner PR mit dem Gitar-Kommentar aus PR #1242, der nur „Monthly PR review limit reached for this author, resets January 1. …“ enthält
- **WHEN** `python3 scripts/pr_wait.py <pr> --once` läuft
- **THEN** lautet das Verdikt `ready` mit Exit 0, die Info-Zeile nennt `monthly review limit reached, no review` und der Bericht empfiehlt kein `--since`

#### Scenario: Geänderter Text oder offener Befund
- **GIVEN** einer dieser Kommentare mit zusätzlichem Satz, anderer Domain oder Adresse, „1 rule failed“ oder einem Review mit offenem Befund, oder derselbe Text von einem anderen Autor oder als Inline-Kommentar
- **WHEN** `pr_wait.py` den Stand bewertet
- **THEN** lautet das Verdikt `action needed`
