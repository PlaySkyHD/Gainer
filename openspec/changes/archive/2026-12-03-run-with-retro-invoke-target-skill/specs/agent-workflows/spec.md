## ADDED Requirements

### Requirement: Zielskill-Aufruf in run-with-retro
`run-with-retro` SHALL den beauftragten Zielskill über den Skill-Mechanismus der Laufzeit mit dem Originalauftrag aufrufen. Das bloße Lesen der SKILL.md des Zielskills und das Nachbauen seiner Schritte SHALL nicht als Aufruf gelten. Die Regel SHALL ohne laufzeitspezifische Toolnamen formuliert sein.

#### Scenario: Ideenaufnahme über run-with-retro
- **GIVEN** ein Agent führt `run-with-retro` mit dem Zielskill `create-idea` aus
- **WHEN** er Schritt 2 ausführt
- **THEN** ruft er `create-idea` über den Skill-Mechanismus seiner Laufzeit mit dem Originalauftrag auf, statt nur dessen SKILL.md zu lesen und das Issue selbst anzulegen
