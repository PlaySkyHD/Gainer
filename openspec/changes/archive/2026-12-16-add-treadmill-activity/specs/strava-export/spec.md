## MODIFIED Requirements

### Requirement: Sportart beim Strava-Export

Der Server SHALL eine Cardio-Einheit mit dem Label ihrer Sportart als Namen (sofern keine Vorlage genannt ist), dem `sport_type` der Sportart (Laufen und Laufband `Run`, Gehen `Walk`, Wandern `Hike`, Rad draußen `Ride`, Rudergerät `Rowing`, Crosstrainer `Elliptical`, Ski-Ergometer `NordicSki`, Stepper `StairStepper`) und `trainer` nur bei Indoor-Arten hochladen. Rad-Ergometer-Einheiten MUST wie bisher ohne nachträglichen `sport_type` hochgeladen werden.

#### Scenario: Laufeinheit
- **GIVEN** eine freie Laufeinheit
- **WHEN** der Worker sie exportiert
- **THEN** heißt die Aktivität „Laufen“, ist keine Trainer-Aktivität und bekommt `sport_type` „Run“

#### Scenario: Ski-Ergometer
- **GIVEN** eine Einheit auf dem Ski-Ergometer
- **WHEN** der Worker sie exportiert
- **THEN** ist sie eine Trainer-Aktivität mit `sport_type` „NordicSki“

#### Scenario: Wanderung und Radtour
- **GIVEN** eine Einheit „Wandern“ und eine Einheit „Rad draußen“
- **WHEN** der Worker sie exportiert
- **THEN** heißen sie „Wandern“ und „Rad draußen“, sind keine Trainer-Aktivitäten und bekommen `sport_type` „Hike“ bzw. „Ride“, die TCX-Sportart `Other` bzw. `Biking`

#### Scenario: Laufband
- **GIVEN** eine freie Einheit auf dem Laufband
- **WHEN** der Worker sie exportiert
- **THEN** heißt die Aktivität „Laufband“, ist eine Trainer-Aktivität mit `sport_type` „Run“ und TCX-Sportart `Running`
