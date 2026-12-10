## ADDED Requirements

### Requirement: Energie der Uhr im Krafttraining

Liefert die Uhr in einem aktiven Krafttraining Energie, MUST die App sie nach der Zählregel aus `cardio` zählen, unabhängig von „Puls im Krafttraining aufzeichnen“. Der Kopf MUST dann „♥ N bpm · M kcal“ zeigen, ohne verbundene Uhr nur „M kcal“; mit Gurt oder ohne Pulsquelle bleibt er unverändert. Beim Beenden MUST das Training `energyMethod = watch` mit der gezählten Energie auf ganze kcal tragen, außer bei `manual` und in den Fällen von „Uhrenergie im fortgesetzten Training“.

#### Scenario: Kopf mit Uhr
- **GIVEN** ein aktives Training mit der Uhr als Quelle, Puls 118 und gezählten 164 kcal
- **WHEN** der Trainingsscreen offen ist
- **THEN** zeigt der Kopf neben der Laufzeit „118 bpm · 164 kcal“, und VoiceOver liest „Puls 118 Schläge pro Minute, Energie 164 Kilokalorien“

#### Scenario: Uhr nicht erreichbar
- **GIVEN** ein aktives Training mit gezählten 164 kcal, und die Uhr gilt nicht mehr als verbunden
- **WHEN** der Trainingsscreen offen ist
- **THEN** zeigt der Kopf „164 kcal“ ohne Puls, bis neue Werte kommen

#### Scenario: Gurt im Krafttraining
- **GIVEN** ein aktives Training mit verbundenem Gurt und 128 bpm
- **WHEN** der Trainingsscreen offen ist
- **THEN** zeigt der Kopf nur „128 bpm“ ohne Energie

#### Scenario: Training mit Uhr beendet
- **GIVEN** ein aktives Training über 58 Minuten mit gezählten 239,6 kcal der Uhr
- **WHEN** der Nutzer das Training beendet
- **THEN** speichert die App 240 kcal mit Methode `watch` ohne Algorithmus, und die Zusammenfassung zeigt „240 kcal aktiv“ ohne „≈“

#### Scenario: Aufzeichnung aus
- **GIVEN** „Puls im Krafttraining aufzeichnen“ ist aus, und die Uhr liefert in einem Training 90 kcal
- **WHEN** der Nutzer das Training beendet
- **THEN** speichert die App keine Pulsreihe, aber 90 kcal mit Methode `watch`

### Requirement: Uhrenergie im fortgesetzten Training

Ein fortgesetztes Training MUST ab seiner Uhrenergie weiterzählen und dabei nur den Zuwachs der Uhr nach dem Fortsetzen zählen. Trug es vorher Energie, die nicht von der Uhr stammt, MUST sie beim Beenden bleiben; eine Schätzung gilt dann für die ganze Dauer.

#### Scenario: Fortgesetztes Training
- **GIVEN** ein beendetes Training mit 200 kcal Methode `watch`
- **WHEN** der Nutzer es fortsetzt, die Uhr 40 kcal misst und er es erneut beendet
- **THEN** speichert die App 240 kcal mit Methode `watch`

#### Scenario: Uhr führt ihre Sitzung nach dem Fortsetzen weiter
- **GIVEN** ein beendetes Training mit 200 kcal Methode `watch`, und der letzte Stand der Uhr vor dem Ende lautete 200 kcal
- **WHEN** der Nutzer es fortsetzt, die Uhr ihre Sitzung weiterführt und 240 kcal meldet und er es erneut beendet
- **THEN** zählt die App nur den Zuwachs von 40 kcal und speichert 240 kcal mit Methode `watch`

#### Scenario: Fortgesetztes Training mit Schätzung
- **GIVEN** ein beendetes Training mit geschätzter Energie (Methode `met`)
- **WHEN** der Nutzer es fortsetzt, die Uhr 40 kcal misst und er es erneut beendet
- **THEN** zeigt der Kopf 40 kcal, und die App speichert eine Schätzung über die ganze Dauer statt der 40 kcal der Uhr

## MODIFIED Requirements

### Requirement: Apple Watch im Krafttraining

Ist die Uhr als Pulsquelle gemerkt, MUST die Gainer-Watch-App beim Start eines Krafttrainings automatisch starten. Die Uhr SHALL Puls, aktuelle Übung mit Satzposition, Zielwert, den Countdown des Pausentimers und „Beenden“ zeigen. Ihre Sitzung misst zusätzlich aktive Energie für das iPhone.

#### Scenario: Training mit Uhr
- **GIVEN** die Uhr ist als Pulsquelle gemerkt
- **WHEN** der Nutzer auf dem iPhone ein Training startet und Bankdrücken einträgt
- **THEN** zeigt die Uhr Puls, „Bankdrücken“, „Satz 1 von 3“ und nach „Pause starten“ den Countdown, und das iPhone erhält ihre Energie
