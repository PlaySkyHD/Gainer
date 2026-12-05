## ADDED Requirements

### Requirement: Erfasster Satz wählt die Pausenart vor

Wird im aktiven Training ein Satz erstmals vollständig erfasst, SHALL die nächste Pause die Art Aufwärmen bei einem Aufwärmsatz und sonst Normal erhalten; ein Dropsatz gilt als Normal. Das MUST ohne Automatik keine Pause starten und eine laufende oder angehaltene Pause unverändert lassen. Korrekturen fertiger Sätze und das Öffnen historischer Trainings wählen nichts vor; „Als Aufwärmsätze eintragen“ wählt höchstens einmal Aufwärmen vor, wenn dabei vollständige Sätze entstanden sind.

#### Scenario: Aufwärmsatz erfasst
- **GIVEN** die Vorgaben 2:00 und 3:00, „Timer automatisch starten“ ist aus und keine Pause läuft
- **WHEN** der Nutzer einen Aufwärmsatz vollständig einträgt
- **THEN** startet keine Pause, und die Timeransicht zeigt 2:00 im Bereit-Zustand

#### Scenario: Arbeitssatz nach Aufwärmen
- **GIVEN** die nächste Pausenart ist Aufwärmen
- **WHEN** der Nutzer einen Arbeitssatz vollständig einträgt
- **THEN** steht 3:00 bereit

#### Scenario: Fertigen Satz korrigieren
- **GIVEN** ein vollständiger Aufwärmsatz und die nächste Pausenart Normal
- **WHEN** der Nutzer dessen Gewicht ändert
- **THEN** bleibt die nächste Pausenart Normal
