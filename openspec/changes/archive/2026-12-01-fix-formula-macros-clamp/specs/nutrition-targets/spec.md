## ADDED Requirements

### Requirement: Formel-Makros neben der Mischung

Mit beobachtetem Wert MUST nur die effektive Rechnung `macrosExceedEnergy` auslösen (Fixture `energy-calculator.json`). Lässt die reine Formel nach Eiweiß und Fett keine Kohlenhydrate übrig, MUST `formulaResults` dort 0 g nennen; Gesamtumsatz, Kalorienziele, Eiweiß und Fett der Formel bleiben unverändert.

#### Scenario: Formel ohne Kohlenhydrate

- **GIVEN** eine Formel mit Ruhetag-Ziel 1.838 kcal, 286 g Eiweiß und 104 g Fett
- **WHEN** mit beobachteten 3.600 kcal und Gewicht 0,7 gerechnet wird
- **THEN** nennen `results` 2.355 und 3.062 kcal mit 68 und 245 g Kohlenhydraten, `formulaResults` 1.838 und 2.545 kcal mit 0 und 116 g, ohne Fehler

#### Scenario: Gemischter Wert ohne Kohlenhydrate

- **GIVEN** dieselbe Person
- **WHEN** mit beobachteten 2.000 kcal und Gewicht 0,7 gerechnet wird (Ruhetag 1.459 kcal)
- **THEN** scheitert die Rechnung mit `macrosExceedEnergy`
