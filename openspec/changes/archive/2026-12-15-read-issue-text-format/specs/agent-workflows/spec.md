## ADDED Requirements

### Requirement: read_issue.py liest mehrere Issues und gibt Text aus
`read_issue.py` SHALL eine oder mehrere Issue-Nummern oder -URLs annehmen und `--format text` neben dem Standard `json` anbieten. `json` SHALL für ein Issue das bisherige Objekt und für mehrere eine Liste in Eingabereihenfolge liefern, `text` je Issue Kopfzeile, URL und unveränderten Body samt Kommentaren, getrennt durch `====`. Jeder Kommentar SHALL `createdAt` tragen. Scheitert ein Issue, SHALL stdout leer bleiben und das Skript mit Exit 1 enden.

#### Scenario: Textausgabe
- **GIVEN** ein Issue mit mehrzeiligem Body und einem Kommentar
- **WHEN** `read_issue.py <n> --repo <owner/repo> --format text` läuft
- **THEN** beginnt die Ausgabe mit `#<n> <title> | state=… | status=… | assignees=… | labels=… | created=… | updated=…`, gefolgt von URL und dem Body ohne JSON-Escapes, und der Kommentar folgt nach `--- Kommentar <author> <createdAt> <url>`

#### Scenario: Mehrere Issues
- **GIVEN** zwei Issue-Nummern
- **WHEN** das Skript sie mit `--format json` beziehungsweise `--format text` liest
- **THEN** liefert `json` eine Liste beider Objekte in Eingabereihenfolge und `text` beide Blöcke getrennt durch eine Zeile `====`

#### Scenario: Ein Issue scheitert
- **GIVEN** zwei Issue-Nummern, deren zweite nicht gelesen werden kann
- **WHEN** das Skript läuft
- **THEN** bleibt stdout leer, stderr nennt `Issue read failed: <eingabe>: <fehler>` und der Exit-Code ist 1

#### Scenario: Einzel-JSON bleibt gleich
- **GIVEN** ein Aufruf mit einem Issue ohne `--format`
- **WHEN** das Skript läuft
- **THEN** ist die Ausgabe dasselbe JSON-Objekt wie bisher, ergänzt nur um `createdAt` je Kommentar vor `updatedAt`
