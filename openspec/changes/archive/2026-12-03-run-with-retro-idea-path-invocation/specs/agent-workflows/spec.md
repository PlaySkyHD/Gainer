## ADDED Requirements

### Requirement: Ideenpfad in run-with-retro
Soll `refinement` in `run-with-retro` eine rohe Idee bearbeiten, SHALL der Agent `create-idea`, danach dessen Retro und anschließend `refinement` mit der bestätigten Issue-URL jeweils über den Skill-Mechanismus der Laufzeit aufrufen. Das bloße Lesen einer SKILL.md SHALL auch hier nicht als Aufruf gelten. Die Regel SHALL ohne laufzeitspezifische Toolnamen formuliert sein.

#### Scenario: Rohe Idee vor refinement
- **GIVEN** ein Agent führt `run-with-retro` mit dem Zielskill `refinement` für eine rohe Idee aus
- **WHEN** er Schritt 2 ausführt
- **THEN** ruft er zuerst `create-idea`, danach `retro` und anschließend `refinement` mit der bestätigten Issue-URL jeweils über den Skill-Mechanismus seiner Laufzeit auf, statt deren SKILL.md nur zu lesen und die Schritte nachzubauen
