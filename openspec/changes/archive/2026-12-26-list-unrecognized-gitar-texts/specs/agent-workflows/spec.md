## ADDED Requirements

### Requirement: Nicht erkannte Gitar-Texte auflisten
`scripts/gitar_unrecognized.py` SHALL aus den Top-Level-Kommentaren von `gitar-bot[bot]` der letzten `--days` Tage jeden Text auflisten, den `scripts/pr_wait.py` nicht erkennt, mit Anzahl, Datum und URL. Kommentare mit offenem Befundzähler SHALL es auslassen. Es SHALL nur lesen, Texte als JSON-Zeichenkette ausgeben und bei Abruffehler oder null Gitar-Kommentaren mit Exit 2 enden.

#### Scenario: Unbekannte Texte
- **GIVEN** Gitar-Kommentare mit bekannter Freigabe, mit unbekannter Schlussformel, mit unbekanntem Hinweis und mit „1 closed / 2 findings“
- **WHEN** `python3 scripts/gitar_unrecognized.py` läuft
- **THEN** nennt es die Zahl der gelesenen Kommentare und nur die unbekannte Schlussformel und den unbekannten Hinweis, gleiche Texte zusammengefasst, und endet mit Exit 0

#### Scenario: Abruf scheitert
- **GIVEN** `gh api` scheitert, läuft länger als 60 Sekunden oder liefert keinen Gitar-Kommentar
- **WHEN** das Skript läuft
- **THEN** gibt es keine Liste aus und endet mit Exit 2
