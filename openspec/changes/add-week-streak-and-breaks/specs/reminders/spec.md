## ADDED Requirements

### Requirement: Keine Trainingserinnerung in der Pause

An Pausentagen MUST NOT eine Erinnerung ans Training kommen. Trägt der Nutzer eine Pause ein, ändert oder löscht er sie, MUST die App neu planen. Die Erinnerungen an Check-in und Wochenrückschau bleiben, wie sie eingestellt sind.

#### Scenario: Pause eingetragen
- **GIVEN** die Erinnerung ans Training ist an und für heute und Mittwoch geplant
- **WHEN** der Nutzer eine Pause von heute bis Sonntag einträgt
- **THEN** verschwinden beide, und die Erinnerung an den Check-in von morgen bleibt
