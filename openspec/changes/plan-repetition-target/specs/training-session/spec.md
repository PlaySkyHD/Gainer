## ADDED Requirements

### Requirement: Ziel des Plans im Training

Ein laufendes Training aus einem Plan SHALL unter dem Übungsnamen das Wiederholungsziel des Plans als „Ziel 3 × 8–10“ zeigen, unabhängig von den Schaltern für Vorschläge. Es folgt dem aktuellen Stand des Plans; Blöcke und Sätze bleiben unverändert. VoiceOver MUST es als ein Element lesen.

#### Scenario: Training aus einem Plan mit Ziel
- **GIVEN** ein Plan mit 3 Arbeitssätzen Bankdrücken und Ziel 8–10, „Vorschläge als Vorwerte“ ist aus
- **WHEN** der Nutzer ein Training daraus startet
- **THEN** steht unter „Bankdrücken“ „Ziel 3 × 8–10“, und VoiceOver liest „Ziel 3 mal 8 bis 10 Wiederholungen“

#### Scenario: Ziel während des Trainings ändern
- **GIVEN** das laufende Training mit „Ziel 3 × 8–10“
- **WHEN** das Ziel im Plan auf 6–8 geändert wird
- **THEN** zeigt das Training „Ziel 3 × 6–8“, und seine Sätze bleiben unverändert

#### Scenario: Kein Ziel
- **WHEN** das Training keinen Plan hat, der Plan fehlt oder die Übung zugeklappt oder beendet ist
- **THEN** zeigt die Übung kein Ziel
