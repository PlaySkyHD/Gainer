## ADDED Requirements

### Requirement: Volltext von Studien im Refinement
Belegt das Refinement eine Rechenregel mit einem Artikel mit PMC-Nummer, SHALL es den Volltext als XML über NCBI E-utilities (`efetch`, `db=pmc`) laden, bei Fehler oder fehlendem `<body` über Europe PMC, weil die PMC-Webseite eine reCAPTCHA-Seite mit HTTP 200 liefern kann. Nur Exit 0 und ein `<body` in der Datei SHALL als Volltext gelten; sonst SHALL es eine andere Quelle wählen. Schwellen SHALL aus dem Text des Artikels stammen, nicht aus dem Suchtreffer.

#### Scenario: Volltext verfügbar
- **GIVEN** eine Rechenregel stützt sich auf `PMC7001906`
- **WHEN** das Refinement die Schwelle belegt
- **THEN** lädt es das XML über `efetch`, prüft Exit 0 und `<body` und zitiert die Schwelle aus dem Artikeltext

#### Scenario: Verlag sperrt den Volltext
- **GIVEN** `efetch` liefert für `PMC10829124` HTTP 200 mit `<article`, aber ohne `<body`, und Europe PMC liefert ebenfalls keinen `<body`
- **WHEN** das Refinement den Beleg prüft
- **THEN** gilt der Volltext als nicht gelesen, und das Refinement wählt eine andere Quelle
