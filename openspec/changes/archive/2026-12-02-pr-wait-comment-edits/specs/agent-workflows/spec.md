## ADDED Requirements

### Requirement: PR-Watch wertet bearbeitete Kommentare
Der PR-Watch-Helfer SHALL einen Kommentar nach dem Zeitpunkt seiner letzten Bearbeitung mit `--since` vergleichen. Ein Review-Bot-Kommentar, der noch seinen Lade-Spinner zeigt, SHALL als ausstehend gelten, nicht als Handlung. Meldet der Helfer Kommentare als Handlung, SHALL der Bericht den `--since`-Wert nennen, der genau diese Kommentare in ihrem aktuellen Stand ausblendet.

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
