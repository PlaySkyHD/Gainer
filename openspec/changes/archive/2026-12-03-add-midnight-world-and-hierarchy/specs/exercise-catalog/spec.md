## MODIFIED Requirements

### Requirement: Übungseditor schützt Änderungen

Verlässt der Nutzer den Übungseditor mit ungespeicherten Änderungen an Name, Typ, Notiz, Faktoren oder Muskeln, SHALL ein Dialog „Sichern“, „Verwerfen“ (rot) und „Abbrechen“ anbieten. Die Faktorfelder SHALL eine dauerhafte Beschriftung haben („Körpergewicht“ mit „%“, „Zusatzgewicht-Faktor“), nicht nur einen Platzhalter.

#### Scenario: Zurück mit Änderung
- **GIVEN** der Nutzer hat im Editor einer eigenen Übung die Notiz geändert
- **WHEN** er zurückwischt
- **THEN** bleibt der Editor offen und ein Dialog bietet „Sichern“, „Verwerfen“ und „Abbrechen“

#### Scenario: Zurück ohne Änderung
- **GIVEN** der Nutzer hat im Editor nichts geändert
- **WHEN** er zurückwischt
- **THEN** schließt der Editor ohne Rückfrage
