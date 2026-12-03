## ADDED Requirements

### Requirement: Ziel-Fortschritt über MCP

`get_body_goals` MUST für das aktive Körperziel `progress` liefern, `get_overview` dasselbe als `goal.progress` und `set_body_goal` nach dem Speichern für das neue Ziel: Bewertung, Gewicht mit Tag, Rest und Anteil oder beim Halten Abstand, Trend seit Zielbeginn, nötige Rate, Messtage. Der Server SHALL wie die App rechnen (Fixture `contracts/fixtures/body-goal-progress.json`), immer für heute, nur aus Ziel und Check-ins des angemeldeten Nutzers. Ohne aktives Ziel MUST `progress` `null` sein.

#### Scenario: Abnehmen auf Kurs
- **GIVEN** Nutzer A nimmt seit 63 Tagen von 84 auf 78 kg ab, Zieldatum in 60 Tagen, und hat in den letzten 28 Tagen achtmal gewogen, heute 82,4 kg; Nutzer B hat ein eigenes Ziel und wiegt an denselben Tagen
- **WHEN** die verbundene App von Nutzer A `get_body_goals` aufruft
- **THEN** nennt `progress` `OnTrack`, 82,4 kg von heute, 4,4 kg Rest, 26 % geschafft, Trend −0,29 kg und nötig −0,51 kg je Woche bei 8 Messtagen, ohne Werte von B

#### Scenario: Halten mit steigendem Gewicht
- **GIVEN** Nutzer B hält 82 kg ohne Zieldatum und wiegt heute nach steigendem Verlauf 83,4 kg
- **WHEN** die verbundene App von Nutzer B `get_body_goals` aufruft
- **THEN** nennt `progress` `WrongDirection`, 1,4 kg Abstand zum Haltegewicht und Trend 0,35 kg je Woche; `remainingKg`, `achievedPercent` und `requiredKgPerWeek` sind `null`

#### Scenario: Immer für heute
- **GIVEN** Nutzer A wie oben
- **WHEN** die verbundene App `get_overview` mit `days` 7 und `endDaysAgo` 20 aufruft
- **THEN** ist `goal.progress` gleich dem Fortschritt aus `get_body_goals`

#### Scenario: Fortschritt nach dem Setzen eines Ziels
- **GIVEN** Nutzer A ohne aktives Ziel mit den acht Messtagen von oben; Nutzer B hat ein eigenes Ziel
- **WHEN** die verbundene App von Nutzer A `set_body_goal` für Abnehmen von 84 auf 78 kg ab vor 28 Tagen aufruft und danach bestätigt Halten bei 82 kg ab heute
- **THEN** liefert das Ergebnis mit Status `Done` je `progress` des gespeicherten Ziels, gleich dem folgenden `get_body_goals`: zuerst `OnTrack` mit 4,4 kg Rest, dann `InsufficientData` mit einem Messtag; Ziel und Check-ins von B bleiben unberührt

#### Scenario: Ohne aktives Ziel
- **GIVEN** Nutzer C hat einen Check-in, aber kein aktives Ziel
- **WHEN** die verbundene App von Nutzer C `get_body_goals` aufruft
- **THEN** ist `progress` `null`, und `get_overview` liefert `goal` `null`

#### Scenario: Gleiche Rechnung wie die App
- **GIVEN** ein Fall der Fixture `contracts/fixtures/body-goal-progress.json`
- **WHEN** der Server ihn mit `BodyGoalProgressCalculator` rechnet
- **THEN** stimmen Status, Datum und alle Werte in Hundertsteln mit `expected` überein
