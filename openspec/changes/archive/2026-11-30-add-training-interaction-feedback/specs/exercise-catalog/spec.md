## ADDED Requirements

### Requirement: Übungseditor schützt Änderungen

Verlässt der Nutzer den Übungseditor mit ungespeicherten Änderungen an Name, Typ, Notiz, Faktoren oder Muskeln, SHALL ein Dialog „Speichern“, „Verwerfen“ (rot) und „Abbrechen“ anbieten. Die Faktorfelder SHALL eine dauerhafte Beschriftung haben („Körpergewicht“ mit „%“, „Zusatzgewicht-Faktor“), nicht nur einen Platzhalter.

#### Scenario: Zurück mit Änderung
- **GIVEN** der Nutzer hat im Editor einer eigenen Übung die Notiz geändert
- **WHEN** er zurückwischt
- **THEN** bleibt der Editor offen und ein Dialog bietet „Speichern“, „Verwerfen“ und „Abbrechen“

#### Scenario: Zurück ohne Änderung
- **GIVEN** der Nutzer hat im Editor nichts geändert
- **WHEN** er zurückwischt
- **THEN** schließt der Editor ohne Rückfrage

### Requirement: Übungslisten und Körperkarte bedienbar

Übungsauswahl und Übungsverwaltung SHALL nach einem Ladefehler „Erneut laden“ anbieten. Ist eine Körperkarte antippbar, SHALL VoiceOver jeden eingefärbten Muskel als Aktion der Karte erreichen. Muskel-Chips SHALL beim Wechsel der Rolle Auswahl-Haptik geben.

#### Scenario: Ladefehler in der Übungsauswahl
- **GIVEN** das Lesen der Übungen scheitert
- **WHEN** die Übungsauswahl erscheint
- **THEN** zeigt sie die Fehlermeldung mit „Erneut laden“, und ein Tipp lädt erneut

