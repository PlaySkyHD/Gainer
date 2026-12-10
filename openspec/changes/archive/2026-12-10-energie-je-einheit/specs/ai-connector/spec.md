## ADDED Requirements

### Requirement: Energie je Einheit in den Trainings-Tools

`get_workout`, `list_workouts` und `get_workout_summary` MUST `energyKcal` und `energyMethod` liefern, `get_cardio_session` und `list_cardio_sessions` zusätzlich zu `energyKcal` die `energyMethod`; ohne Energie beide null. Die Beschreibungen MUST sagen, dass es aktive Energie über dem Grundumsatz ist, `met` aus Dauer und Körpergewicht geschätzt ist, Schätzungen unsicher sind und Uhr- und exportierte Werte schon in der Tagesaktivität stecken und nie addiert werden.

#### Scenario: Eigenes Training mit Energie
- **GIVEN** Nutzer A hat ein Krafttraining mit 200 kcal Methode `met`, Nutzer B eines ohne Energie
- **WHEN** die verbundene App von A `get_workout` und `list_workouts` aufruft
- **THEN** liefern beide 200 und `met`, und B sieht weder das Training noch die Werte von A

#### Scenario: Cardio mit Herkunft der Energie
- **GIVEN** eine aus Apple Health importierte Einheit mit 412 kcal
- **WHEN** die App `get_cardio_session` aufruft
- **THEN** liefert sie 412 und `imported`

### Requirement: Energie beim Eintragen über MCP

`log_workout` MUST die Energie des Trainings wie die App schätzen, mit Profil und dem jüngsten Check-in-Gewicht am oder vor dem lokalen Starttag (Europe/Berlin). `update_workout` MUST eine Schätzung oder fehlende Energie neu rechnen und eine Energie mit Methode `watch` behalten.

#### Scenario: Training per MCP eintragen
- **GIVEN** Nutzer A, Mann, 35 Jahre, 180 cm, Check-in 80 kg
- **WHEN** die App `log_workout` mit 58 Minuten aufruft
- **THEN** hat das Training 200 kcal mit Methode `met`

#### Scenario: Korrektur rechnet neu
- **GIVEN** ein Training von A mit Methode `met` und danach ein neues Check-in mit 90 kg am selben Tag
- **WHEN** A es mit `update_workout` korrigiert und bestätigt
- **THEN** rechnet der Server die Energie mit 90 kg neu

#### Scenario: Ohne Gewicht
- **GIVEN** ein Nutzer ohne Check-in-Gewicht
- **WHEN** die App `log_workout` aufruft
- **THEN** sind `energyKcal` und `energyMethod` null
