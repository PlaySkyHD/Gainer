## ADDED Requirements

### Requirement: Aufwärmzeit wählen

Die Aufwärmzeit ohne Alarm (0, 1, 2, 3 oder 5 min) SHALL in „Cardio starten“ und in den Cardio-Einstellungen mit runden Knöpfen Minus und Plus von mindestens 44 pt gewählt werden. 0 heißt „Ohne“. Am Ende der Stufen MUST der jeweilige Knopf gesperrt sein.

#### Scenario: Längste Stufe
- **GIVEN** in „Cardio starten“ steht die Aufwärmzeit auf 3 min
- **WHEN** der Nutzer „+“ tippt
- **THEN** steht „5 min“ und „+“ ist gesperrt
- **AND** „Starten“ übernimmt 300 s Aufwärmzeit

#### Scenario: Ohne Aufwärmen
- **GIVEN** die Aufwärmzeit steht auf 1 min
- **WHEN** der Nutzer „−“ tippt
- **THEN** steht „Ohne“ und „−“ ist gesperrt
