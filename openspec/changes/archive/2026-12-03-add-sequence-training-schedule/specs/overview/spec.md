## ADDED Requirements

### Requirement: Kalender in der Reihenfolge

Im Rhythmus-Modus Reihenfolge MUST der Monatskalender keine Markierungen „Geplant“ und „Verpasst“ zeigen, und die Legende MUST sie nicht nennen. Die Plan-Karte eines vergangenen Tages zeigt nur beendete Trainings, ein künftiger Tag ohne Eintrag „Nichts geplant“, und heute das Panel aus der Anforderung „Heute-Karte in der Reihenfolge“ von `training-schedule`.

#### Scenario: Monat in der Reihenfolge
- **GIVEN** die Reihenfolge A, B, C, gestern wurde A beendet, vorgestern nichts
- **WHEN** der Nutzer den Monatskalender öffnet
- **THEN** trägt gestern die Markierung Krafttraining, vorgestern keine Markierung, und die Legende nennt weder „Geplant“ noch „Verpasst“
