## MODIFIED Requirements

### Requirement: PR-Watch wertet bearbeitete Kommentare
Der Helfer SHALL Kommentare nach letzter Bearbeitung mit `--since` vergleichen. Ein Review-Bot-Kommentar mit Lade-Spinner SHALL ausstehend sein, von Gitar vor der Commit-Zeit des Heads und ohne offenen Befund nur Info. Ein vollständig erkannter Top-Level-Kommentar von `gitar-bot[bot]` ohne offenen Befund SHALL Info sein, eine CI-Analyse nur ohne roten Check; ungeprüfte Dependencies zählen als bekannt. Der Bericht SHALL den `--since`-Wert nennen, der genau die gemeldeten Handlungen ausblendet.

#### Scenario: Befund per Edit nach dem Platzhalter
- **GIVEN** ein Bot-Kommentar wurde vor `--since` erstellt und danach mit einem Ergebnis bearbeitet
- **WHEN** der Helfer den PR prüft
- **THEN** meldet er den Kommentar als Handlung.

#### Scenario: Platzhalter mit Spinner
- **GIVEN** ein neuer Review-Bot-Kommentar zeigt noch seinen Lade-Spinner
- **WHEN** der Helfer den PR prüft
- **THEN** ist der PR ausstehend und der Kommentar keine Handlung.

#### Scenario: Erledigte Kommentare nicht erneut melden
- **GIVEN** der Bericht meldete Kommentare und nannte einen `--since`-Wert
- **WHEN** der Helfer mit diesem Wert erneut prüft und kein Kommentar seither bearbeitet oder neu erstellt wurde
- **THEN** meldet er diese Kommentare nicht erneut.

#### Scenario: Überholte Gitar-CI-Analyse und Approval ohne Befund
- **GIVEN** ein neuer Gitar-Kommentar enthält eine „CI failed“-Analyse und ein `✅ Approved`-Review mit vollständig geschlossenen Findings, und kein Check am Head ist fehlgeschlagen
- **WHEN** der Helfer den sonst sauberen PR prüft
- **THEN** steht der Kommentar als Info im Bericht, nennt keinen `--since`-Wert und der Helfer endet mit Exit 0.

#### Scenario: Gitar-CI-Analyse bei rotem Check
- **GIVEN** derselbe Gitar-Kommentar und ein fehlgeschlagener Check am Head
- **WHEN** der Helfer den PR prüft
- **THEN** meldet er Kommentar und Check als Handlung.

#### Scenario: Gitar-Kommentar mit offenem oder unbekanntem Inhalt
- **GIVEN** ein Gitar-Kommentar mit `✅ Approved`, aber offenem Finding, unbekanntem Abschnitt oder Zusatztext, oder derselbe Text von einem anderen Autor oder als Inline-Kommentar
- **WHEN** der Helfer den PR prüft
- **THEN** meldet er den Kommentar als Handlung.

#### Scenario: Gitar-Approval mit nicht geprüften Dependencies
- **GIVEN** ein neuer Gitar-Kommentar mit `✅ Approved` ohne Befund, dessen Verification `Dependencies 0/<N> checked`, einen Unterabschnitt `Dependencies` mit `0/<N> checked`, Paketzeilen mit `Not checked` und `<M> more dependencies` zeigt, und alle Checks am Head sind grün
- **WHEN** der Helfer den sonst sauberen PR prüft
- **THEN** steht der Kommentar als Info im Bericht, nennt keinen `--since`-Wert und der Helfer endet mit Exit 0.

#### Scenario: Geprüfte oder unklare Dependencies
- **GIVEN** derselbe Kommentar, aber mit einem Zähler, der weder `0/<N>` noch `<N>/<N>` mit `No known advisories` ist, widersprüchlichen Gesamtzahlen, einer Paketzeile mit anderem Status oder Zusatztext, einem unbekannten Unterabschnitt oder Dependency-Text außerhalb des Dependencies-Teils
- **WHEN** der Helfer den PR prüft
- **THEN** meldet er den Kommentar als Handlung.

#### Scenario: Veralteter Spinner vor dem aktuellen Head
- **GIVEN** ein Top-Level-Kommentar von `gitar-bot[bot]` mit Lade-Spinner und ohne offenen Befund, zuletzt vor dem Commit-Zeitpunkt des Heads bearbeitet, und ein noch älteres `--since`
- **WHEN** der Helfer den sonst grünen PR prüft
- **THEN** steht der Kommentar als Info im Bericht und der Helfer endet mit `ready` und Exit 0
- **AND** ein nach dem Commit-Zeitpunkt bearbeiteter Spinner-Kommentar, ein Inline-Kommentar oder ein anderer Autor bleibt ausstehend.

#### Scenario: Veralteter Spinner über offenem Befund
- **GIVEN** derselbe veraltete Kommentar, dessen Spinner wie in PR #1096 über einem Review mit offenem Befund oder über einem unbekannten Abschnitt steht
- **WHEN** der Helfer den PR prüft
- **THEN** meldet er den Kommentar als Handlung.

## ADDED Requirements

### Requirement: Gitar-Nutzungshinweise ohne Review sind Info

Der PR-Watch-Helfer SHALL einen Top-Level-Kommentar von `gitar-bot[bot]` ohne CI-Analyse und Review als Info mit Grund melden, wenn er den Free-Plan- oder Monatslimit-Hinweis enthält und alles Übrige bekannt und harmlos ist. Der Hinweis SHALL bis auf Link-Parameter beziehungsweise Datum dem bekannten Wortlaut entsprechen und zählt nicht als Review. Jeder andere Text und jeder offene Befund SHALL Handlung bleiben.

#### Scenario: Nur Free-Plan-Hinweis
- **GIVEN** ein sonst grüner PR mit dem Gitar-Kommentar aus PR #1157: Free-Plan-Hinweis und Fußzeile
- **WHEN** `python3 scripts/pr_wait.py <pr> --once` läuft
- **THEN** lautet das Verdikt `ready` mit Exit 0, die Info-Zeile nennt `free plan notice, no review` und der Bericht empfiehlt kein `--since`

#### Scenario: Monatslimit-Hinweis mit neutraler Verification
- **GIVEN** ein sonst grüner PR mit dem Gitar-Kommentar aus PR #1155: Monatslimit-Hinweis und Verification mit „No rules evaluated“ und „Not enabled“ für „Functional validation“ und „Auto-approval“
- **WHEN** `python3 scripts/pr_wait.py <pr> --once` läuft
- **THEN** lautet das Verdikt `ready` mit Exit 0, die Info-Zeile nennt `monthly review limit notice, no review` und der Bericht empfiehlt kein `--since`

#### Scenario: Geänderter Text oder offener Befund
- **GIVEN** einer dieser Kommentare mit zusätzlichem Satz, anderer Domain oder Adresse, „1 rule failed“ oder einem Review mit offenem Befund, oder derselbe Text von einem anderen Autor oder als Inline-Kommentar
- **WHEN** `pr_wait.py` den Stand bewertet
- **THEN** lautet das Verdikt `action needed`
