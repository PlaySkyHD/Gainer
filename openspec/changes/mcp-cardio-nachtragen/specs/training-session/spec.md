## MODIFIED Requirements

### Requirement: Cardio-Block automatisch erledigt

Ein Cardio-Block eines Trainings MUST als erledigt gelten, wenn an dem lokalen Tag, an dem das Training begann, eine Cardio-Einheit derselben Sportart beginnt, gleich ob in Gainer aufgezeichnet, aus Apple Health übernommen oder über den Assistenten nachgetragen. Das wird nicht gespeichert; ohne die Einheit ist der Block wieder offen, sofern er nicht von Hand abgehakt ist. App und Server MUST gleich entscheiden (gemeinsame Fixture).

#### Scenario: Einheit aus Apple Health
- **GIVEN** ein Training von heute mit „Crosstrainer · 5 min“, und Apple Health liefert heute ein Crosstrainer-Workout
- **WHEN** der Nutzer den Trainingsscreen öffnet
- **THEN** ist der Block erledigt, die Zeile nennt „Cardio-Einheit erfasst“, und ihr Haken lässt sich nicht öffnen

#### Scenario: Andere Sportart oder anderer Tag
- **GIVEN** ein Training von heute mit „Crosstrainer · 5 min“
- **WHEN** heute nur eine Einheit auf dem Rad-Ergometer und gestern eine auf dem Crosstrainer existiert
- **THEN** ist der Block offen

#### Scenario: Nachgetragene Einheit
- **GIVEN** ein Training von gestern mit „Laufen · 10 min“
- **WHEN** der Assistent für gestern einen Lauf mit `log_cardio_session` nachträgt
- **THEN** zeigt `get_workout` den Block als erledigt durch eine Cardio-Einheit, wie in der App
