## ADDED Requirements

### Requirement: Gewählte Kennzahl mit Werten

Die Übungsstatistik MUST eine gewählte Kennzahl nur behalten, solange mindestens eine gezeigte Einheit der Übung dafür einen Wert hat. Sonst, etwa nach dem Ausschalten der Aufwärmsätze, wählt sie eine Kennzahl mit Werten nach der jüngsten Einheit.

#### Scenario: Aufwärmsätze ausgeschaltet
- **GIVEN** eine Übung mit Sätzen auf Zeit und in Wiederholungen nur Aufwärmsätzen, eingeschaltete Aufwärmsätze und die gewählte Kennzahl 1RM
- **WHEN** der Nutzer die Aufwärmsätze ausschaltet
- **THEN** zeigt der Graph die längste Zeit mit ihren Werten

#### Scenario: Kennzahl hat weiter Werte
- **GIVEN** eine Übung mit Arbeits- und Aufwärmsätzen in Wiederholungen und die gewählte Kennzahl Volumen
- **WHEN** der Nutzer die Aufwärmsätze aus- oder einschaltet
- **THEN** bleibt Volumen gewählt
