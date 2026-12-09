## ADDED Requirements

### Requirement: Cardio-Blöcke ohne Wirkung auf Kennzahlen

Cardio-Blöcke aus Plänen und Trainings sind keine Sätze und MUST NOT in Volumen, Satz- und Wiederholungszahlen, Muskelvolumen, Rekorde, Vorwerte oder Alternativen einfließen.

#### Scenario: Training mit Cardio-Blöcken
- **GIVEN** ein abgeschlossenes Training mit zwei Sätzen Bankdrücken 60 kg × 10 und zwei erledigten Cardio-Blöcken
- **WHEN** Volumen, Satzanzahl und Muskelvolumen berechnet werden
- **THEN** sind sie gleich wie beim selben Training ohne Cardio-Blöcke
