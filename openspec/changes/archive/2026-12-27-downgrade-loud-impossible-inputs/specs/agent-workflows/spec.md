## ADDED Requirements

### Requirement: Laut scheiternde Eingaben ohne Vorkommen sind Hinweise
`code-review.instructions.md` SHALL einen nachgestellten Fehler, auch bei berührtem Akzeptanzkriterium, nur dann als Hinweis einstufen, wenn belegt ist: Die Eingabe fehlt im Repository und in den erwarteten Daten (Suche genannt), kein Nutzer oder fremder Client kann sie einbringen (PR-Dateien zählen nicht), und der Code scheitert laut, ohne etwas zu übersehen oder Daten zu ändern. Das Kriterium gilt dann als erfüllt. `review_brief.py --issue` und `implement-issue` SHALL darauf verweisen.

#### Scenario: Unmöglicher Dateiname bricht die Prüfung ab
- **GIVEN** ein Skript bricht bei einem Dateinamen mit ungültigem UTF-8 mit Fehler ab, und die genannte Suche findet im Repository keinen solchen Namen
- **WHEN** der Reviewer den nachgestellten Fehler einstuft
- **THEN** meldet er ihn als Hinweis, und das berührte Akzeptanzkriterium gilt als erfüllt

#### Scenario: Prüfung übersieht die Eingabe still
- **GIVEN** dieselbe Eingabe kommt nicht vor, aber das Skript überspringt sie ohne Meldung
- **WHEN** der Reviewer den Fehler einstuft
- **THEN** gilt die übliche Einstufung

#### Scenario: Nutzer kann die Eingabe senden
- **GIVEN** ein Endpunkt scheitert laut an einem Wert, den ein Client senden kann
- **WHEN** der Reviewer den Fehler einstuft
- **THEN** gilt die übliche Einstufung, auch wenn der Wert bisher nicht vorkam
