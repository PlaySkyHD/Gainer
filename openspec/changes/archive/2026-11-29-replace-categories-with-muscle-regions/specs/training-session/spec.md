## MODIFIED Requirements

### Requirement: Übungsauswahl

Die Übungsauswahl SHALL als Sheet mit „Abbrechen“, Titel, „+“ (neue Übung) und „…“ oben, einem Suchfeld und einer Liste der Körperregionen mit Pfeilen erscheinen; „Ohne Muskelzuordnung“ steht nur da, wenn es solche Übungen gibt. Unten steht ein Umschalter „Normal | Supersatz“; im Supersatz-Modus sind mehrere Übungen markierbar.

#### Scenario: Supersatz wählen
- **GIVEN** die Übungsauswahl im Modus „Supersatz“
- **WHEN** der Nutzer in den Regionen „Arme“ und „Brust“ je eine Übung markiert und bestätigt
- **THEN** werden beide Übungen als Superset hinzugefügt
