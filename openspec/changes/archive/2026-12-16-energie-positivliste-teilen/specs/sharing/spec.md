## MODIFIED Requirements

### Requirement: Geschätzte Energie nur mit Körpergewicht

Zeigt eine Seite kein Körpergewicht (Schalter aus, bei Cardio immer), MUST ihre Momentaufnahme bei Training, Tag, Woche und Cardio nur gemessene oder eingetragene Energie (Methoden `watch`, `imported`, `manual`) enthalten. Jede andere Methode gilt als Schätzung (heute `power`, `heartRate`, `speed`, `met`) und MUST fehlen, weil sie linear vom Körpergewicht abhängt. Eine Energiesumme, die eine ausgeblendete Schätzung enthielte, MUST ganz fehlen. In „Einheiten“ steht dann „ausgeblendet“.

#### Scenario: Krafttraining mit Schätzung ohne Körpergewicht
- **GIVEN** ein Krafttraining mit 295 kcal, Methode `met`
- **WHEN** Nutzer A einen Link ohne Körpergewicht erstellt
- **THEN** enthält die Momentaufnahme weder 295 kcal noch die Methode, und die Kachel „Energie“ fehlt

#### Scenario: Krafttraining mit Schätzung und Körpergewicht
- **GIVEN** dasselbe Training
- **WHEN** Nutzer A einen Link mit Körpergewicht erstellt
- **THEN** zeigt die Kachel „≈ 295 kcal“ mit „Energie, aus Dauer und Gewicht geschätzt“

#### Scenario: Cardio mit Schätzung
- **GIVEN** ein Lauf mit 410 kcal, Methode `speed`, und ein zweiter Lauf mit 820 kcal, Methode `watch`
- **WHEN** Nutzer A beide teilt
- **THEN** enthält die Momentaufnahme des ersten keine Energie, und die Seite des zweiten zeigt „820 kcal“ mit „Energie, Apple Watch“

#### Scenario: Woche mit gemischten Methoden
- **GIVEN** eine Woche mit einem Lauf mit 420 kcal von der Apple Watch und einem Krafttraining mit 310 kcal, Methode `met`
- **WHEN** Nutzer A die Woche ohne Körpergewicht teilt
- **THEN** zeigt „Einheiten“ beim Lauf „420 kcal · Apple Watch“ und beim Krafttraining „ausgeblendet“, die Momentaufnahme enthält 310 kcal nicht, und die Seite zeigt keine Energiesumme
