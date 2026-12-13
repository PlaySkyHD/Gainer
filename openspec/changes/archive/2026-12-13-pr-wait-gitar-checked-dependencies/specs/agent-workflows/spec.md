## ADDED Requirements

### Requirement: Gitar-Verification mit vollständig geprüften Dependencies
`scripts/pr_wait.py` SHALL einen Verification-Block von `gitar-bot[bot]` auch als bekannt werten, wenn Eltern- und Unterabschnitt dieselbe vollständige Prüfung `<N>/<N> checked` zeigen, der Unterabschnitt danach genau das Badge `No known advisories` trägt und nur Paketzeilen mit `No advisories` sowie `<M> more dependencies` enthält. Teilprüfung, Advisory, anderer Paketstatus, fehlendes Badge oder Zusatztext SHALL Handlung bleiben.

#### Scenario: Geprüfte Dependencies aus PR #885
- **GIVEN** ein sonst grüner PR mit dem Gitar-Kommentar aus PR #885: „✅ Approved; no issues were found.“, Verification `Dependencies 7/7 checked`, Unterabschnitt mit `7/7 checked` und `No known advisories`, fünf Paketzeilen `No advisories` und `2 more dependencies`
- **WHEN** `python3 scripts/pr_wait.py <pr> --once` läuft
- **THEN** lautet das Verdikt `ready` mit Exit 0, der Bericht enthält `info: comment from gitar-bot[bot] needs no action (Code Review approved, no issues found)` und nennt keinen `--since`-Wert

#### Scenario: Teilprüfung oder Advisory
- **GIVEN** derselbe Kommentar mit `6/7 checked` im Unterabschnitt oder in beiden Zählern, Elternzähler `7/8` oder ohne Elternzähler, einer Paketzeile mit `1 advisory` oder `Not checked`, ohne oder mit vertauschtem Badge `No known advisories` oder mit Zusatztext
- **WHEN** `pr_wait.py` den Stand bewertet
- **THEN** lautet das Verdikt `action needed`

## MODIFIED Requirements

### Requirement: PR-Watch wertet bearbeitete Kommentare
Der PR-Watch-Helfer SHALL Kommentare nach ihrer letzten Bearbeitung mit `--since` vergleichen. Ein Review-Bot-Kommentar mit Lade-Spinner SHALL ausstehend sein. Ein vollständig erkannter Top-Level-Kommentar von `gitar-bot[bot]` ohne offenen Befund SHALL Info sein, eine CI-Analyse nur ohne fehlgeschlagenen Check; nicht geprüfte Dependencies in Verification zählen als bekannt. Der Bericht SHALL den `--since`-Wert nennen, der genau die als Handlung gemeldeten Kommentare ausblendet.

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
