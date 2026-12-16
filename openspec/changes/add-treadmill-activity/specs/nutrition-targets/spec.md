## MODIFIED Requirements

### Requirement: MET-Werte des Bedarfsrechners

Die MET-Werte (2024 Adult Compendium) MUST je leicht / moderat / hoch gelten; Näherungen (\*) sind im Code markiert:

| kind | MET |
|---|---|
| `strength` | 3,5 / 5,0 / 6,0 |
| `IndoorCycling` | 4,0 / 6,8 / 10,3 |
| `OutdoorCycling` | 4,3 / 7,0 / 9,0 |
| `Running` | 8,5 / 9,3 / 11,8 |
| `Walking` | 3,0 / 3,8 / 4,8 |
| `Hiking` | 3,8 / 5,3 / 6,0 |
| `Treadmill` | 3,8 / 4,8 / 8,5 |
| `Rowing`, `SkiErgometer`* | 5,0 / 7,3 / 11,0 |
| `Elliptical`*, `StairStepper`* | 5,0 / 7,0 / 9,0 |

#### Scenario: Näherung für den Skiergometer

- **GIVEN** zwei sonst gleiche Eingaben mit `Rowing` und `SkiErgometer`
- **WHEN** der Bedarf berechnet wird
- **THEN** sind die Ergebniswerte gleich

#### Scenario: Wandern im Bedarfsrechner

- **GIVEN** eine Einheit `Hiking` mit Intensität moderat, 120 min, einmal je Woche, bei 80 kg
- **WHEN** der Bedarf berechnet wird
- **THEN** rechnet der Bedarfsrechner mit MET 5,3, in App und Server gleich (`contracts/fixtures/energy-calculator.json`)

#### Scenario: Laufband im Bedarfsrechner

- **GIVEN** eine Einheit `Treadmill` mit Intensität moderat
- **WHEN** der Bedarf berechnet wird
- **THEN** rechnet der Bedarfsrechner mit MET 4,8, in App und Server gleich (`contracts/fixtures/energy-calculator.json`)
