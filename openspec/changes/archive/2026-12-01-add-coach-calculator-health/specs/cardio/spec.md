## ADDED Requirements

### Requirement: Workouts aus Apple Health übernehmen

Nach der Freigabe MUST die App bei Start und Rückkehr neue Workouts aus Apple Health als Cardio-Einheiten mit `source` `healthKit` und Quellname anlegen: Laufen, Gehen, Indoor-Rad, Rudern, Crosstrainer (`Elliptical`), Stepper, Indoor-Skilanglauf (`SkiErgometer`), mit Distanz, aktiver Energie und Puls. Andere Sportarten MUST übersprungen werden. Importierte Einheiten MUST NOT nach Apple Health exportiert werden und zählen im Aktivitätsvorschlag wie aufgezeichnete.

#### Scenario: Krafttraining der Uhr
- **GIVEN** ein Krafttraining-Workout der Uhr in Apple Health
- **WHEN** die App importiert
- **THEN** entsteht keine Cardio-Einheit

### Requirement: Doppelte Workouts überspringen

Die importierte Einheit MUST die UUID des Workouts als ID haben. Übersprungen werden Workouts, die Gainer selbst exportiert hat, bekannte oder gelöschte IDs und Workouts, die sich mit einer vorhandenen Einheit zu mindestens 50 % der kürzeren Dauer überschneiden. Von sich überschneidenden neuen Workouts MUST eines bleiben, bevorzugt nicht von Strava.

#### Scenario: Uhr und Strava liefern dasselbe Workout
- **GIVEN** ein Crosstrainer-Workout der Apple Watch und dieselbe Aktivität von Strava in Apple Health
- **WHEN** die App geöffnet wird
- **THEN** entsteht genau eine Einheit `Elliptical` mit der Quelle der Uhr
- **AND** ein weiterer Lauf legt nichts mehr an

#### Scenario: Gelöschte Einheit
- **GIVEN** der Nutzer hat eine importierte Einheit gelöscht
- **WHEN** die App erneut importiert
- **THEN** kommt die Einheit nicht zurück
