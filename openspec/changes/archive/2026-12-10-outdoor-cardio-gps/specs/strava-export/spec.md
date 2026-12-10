## MODIFIED Requirements

### Requirement: Sportart beim Strava-Export

Der Server SHALL eine Cardio-Einheit mit dem Label ihrer Sportart als Namen (sofern keine Vorlage genannt ist), dem `sport_type` der Sportart (Laufen `Run`, Gehen `Walk`, Wandern `Hike`, Rad draußen `Ride`, Rudergerät `Rowing`, Crosstrainer `Elliptical`, Ski-Ergometer `NordicSki`, Stepper `StairStepper`) und `trainer` nur bei Indoor-Arten hochladen. Rad-Ergometer-Einheiten MUST wie bisher ohne nachträglichen `sport_type` hochgeladen werden.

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

## ADDED Requirements

### Requirement: Strava mit GPS

Hat eine Einheit eine Strecke, MUST der TCX-Upload je Trackpoint Zeit, `Position`, `AltitudeMeters` (falls vorhanden), die Distanz aus der Strecke und den Puls in der Reihenfolge der Garmin-XSD enthalten; zwischen Segmenten zählt keine Distanz. Liegt die Strecke noch nicht auf dem Server, MUST der Export bis 7 Tage nach Ende warten und danach ohne GPS hochladen.

#### Scenario: Lauf mit Strecke
- **GIVEN** ein Lauf mit hochgeladener Strecke und Strava-Export für Cardio
- **WHEN** der Worker ihn exportiert
- **THEN** enthält die TCX-Datei je Trackpoint `Time`, `Position`, `AltitudeMeters`, `DistanceMeters` und `HeartRateBpm` in dieser Reihenfolge

#### Scenario: Strecke fehlt noch
- **GIVEN** ein Lauf mit `trackRecorded`, dessen Strecke noch nicht hochgeladen ist, vor 2 Tagen beendet
- **WHEN** der Worker die Warteschlange abarbeitet
- **THEN** wartet der Export, und nach dem Upload der Strecke geht er mit GPS hinaus

#### Scenario: Strecke kommt nie
- **GIVEN** ein Lauf mit `trackRecorded` ohne Strecke, vor 8 Tagen beendet
- **WHEN** der Worker die Warteschlange abarbeitet
- **THEN** lädt er den Lauf ohne GPS hoch
