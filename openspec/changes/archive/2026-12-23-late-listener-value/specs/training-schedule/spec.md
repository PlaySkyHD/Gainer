## ADDED Requirements

### Requirement: Rhythmus nach dem Ende eines laufenden Trainings

Endet ein laufendes Training, SHALL der Trainings-Tab (Pläne) den neuen Stand des Rhythmus ohne Neustart zeigen. Das MUST auch gelten, wenn das Training beim Aufbau des Tabs schon lief.

#### Scenario: Training lief schon beim Aufbau
- **GIVEN** ein Zyklus aus „Push A“ und „Pull B“, und ein Training aus „Push A“ läuft, bevor der Trainings-Tab aufgebaut wird
- **WHEN** der Nutzer das Training beendet
- **THEN** zeigt die Heute-Karte ohne Neustart „Heute erledigt: Push A“
