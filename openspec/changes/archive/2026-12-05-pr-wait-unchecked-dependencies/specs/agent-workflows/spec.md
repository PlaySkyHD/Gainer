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
- **GIVEN** derselbe Kommentar, aber mit einem Zähler ungleich `0/<N>`, widersprüchlichen Gesamtzahlen, einer Paketzeile mit anderem Status oder Zusatztext, einem unbekannten Unterabschnitt oder Dependency-Text außerhalb des Dependencies-Teils
- **WHEN** der Helfer den PR prüft
- **THEN** meldet er den Kommentar als Handlung.
