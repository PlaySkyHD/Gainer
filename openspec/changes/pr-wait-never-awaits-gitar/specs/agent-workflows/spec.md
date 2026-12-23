## MODIFIED Requirements

### Requirement: PR-Watch wertet bearbeitete Kommentare
Der Helfer SHALL Kommentare nach letzter Bearbeitung mit `--since` vergleichen. Ein Review-Bot-Kommentar mit Lade-Spinner SHALL ausstehend sein, außer top-level von `gitar-bot[bot]`: ohne offenen Befund Info. Ein vollständig erkannter Top-Level-Kommentar von `gitar-bot[bot]` ohne offenen Befund SHALL Info sein, eine CI-Analyse nur ohne roten Check; ungeprüfte Dependencies zählen als bekannt. Der Bericht SHALL den `--since`-Wert nennen, der genau die gemeldeten Handlungen ausblendet.

#### Scenario: Befund per Edit nach dem Platzhalter
- **GIVEN** ein Bot-Kommentar wurde vor `--since` erstellt und danach mit einem Ergebnis bearbeitet
- **WHEN** der Helfer den PR prüft
- **THEN** meldet er den Kommentar als Handlung.

#### Scenario: Platzhalter mit Spinner
- **GIVEN** ein neuer Kommentar mit Lade-Spinner von einem anderen Autor als `gitar-bot[bot]` oder als Inline-Kommentar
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
- **GIVEN** ein Top-Level-Kommentar von `gitar-bot[bot]` mit Lade-Spinner und ohne offenen Befund, zuletzt vor oder nach dem Commit-Zeitpunkt des Heads bearbeitet, und ein noch älteres `--since`
- **WHEN** der Helfer den sonst grünen PR prüft
- **THEN** steht der Kommentar als Info ohne Review-Ergebnis im Bericht und der Helfer endet mit `ready` und Exit 0.

#### Scenario: Veralteter Spinner über offenem Befund
- **GIVEN** derselbe Kommentar, vor oder nach dem Commit-Zeitpunkt des Heads bearbeitet, dessen Spinner wie in PR #1096 über einem Review mit offenem Befund oder über einem unbekannten Abschnitt steht
- **WHEN** der Helfer den PR prüft
- **THEN** meldet er den Kommentar als Handlung.

## ADDED Requirements

### Requirement: Merge wartet nicht auf Gitar
Ein fehlendes, laufendes oder hängendes Gitar-Review SHALL weder den PR-Watch-Helfer ausstehend halten noch den Merge blockieren oder eine Nutzerfreigabe verlangen. Laufende Check-Runs und unfertige Suiten der App `gitar-bot` SHALL nicht als ausstehend zählen, auch nicht als alleinige Ursache von `mergeable_state=unstable`. Ein fehlgeschlagener Gitar-Check und offene Befunde SHALL Handlung bleiben. Hat der Head nur Gitar-Checks, SHALL er ausstehend bleiben.

#### Scenario: Laufender Gitar-Check
- **GIVEN** ein sonst grüner PR mit `mergeable_state=unstable`, dessen Check-Run oder Suite der App `gitar-bot` noch nicht fertig ist
- **WHEN** der Helfer den PR prüft
- **THEN** lautet das Verdikt `ready` mit Exit 0, und ein laufender Check-Run steht als Info im Bericht
- **AND** der Agent merged ohne Nutzerfreigabe, sobald die übrigen Merge-Kriterien erfüllt sind.

#### Scenario: Anderer Check läuft oder nur Gitar-Checks vorhanden
- **GIVEN** am Head läuft ein Check einer anderen App, oder der Head hat ausschließlich Checks der App `gitar-bot`
- **WHEN** der Helfer den PR prüft
- **THEN** ist der PR ausstehend, und die ausstehende Zeile nennt keinen Gitar-Check.

#### Scenario: Fehlgeschlagener Gitar-Check
- **GIVEN** ein sonst grüner PR mit fehlgeschlagenem Check-Run der App `gitar-bot`
- **WHEN** der Helfer den PR prüft
- **THEN** meldet er den Check als Handlung.

#### Scenario: Offener Befund bei laufendem Gitar-Review
- **GIVEN** Gitars Lade-Spinner steht über einem offenen Befund
- **WHEN** der Agent den PR zum Merge prüft
- **THEN** behebt er den Befund oder stuft ihn begründet ein und prüft mit dem genannten `--since` erneut, ohne auf Gitar zu warten.
