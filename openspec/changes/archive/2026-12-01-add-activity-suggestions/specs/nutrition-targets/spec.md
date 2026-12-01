## ADDED Requirements

### Requirement: Aktivitätsvorschläge für den Bedarfsrechner

Server und App MUST gleich aus den 28 lokalen Tagen bis einschließlich gestern vorschlagen: `dailyActivityLevel`, `avgSteps`, `stepDays`, `sessions` im Format des Rechners und `notes`. Workouts und Cardio-Einheiten gehören zum lokalen Tag ihres Beginns. Nur beendete Einheiten mit Ende nach Beginn zählen; die Dauer ist die Differenz der UTC-Zeitpunkte.

#### Scenario: Fensterränder

- **GIVEN** Trainings vor 29 und 28 Tagen, gestern und heute
- **WHEN** die Vorschläge am heutigen Tag berechnet werden
- **THEN** zählen nur das Training vor 28 Tagen und das von gestern

### Requirement: Vorgeschlagene Alltagsstufe aus Schritten

Nur Tage mit Schrittwert MUST zählen, auch mit 0; ein Tag zählt einmal. Unter 14 solchen Tagen fehlen Stufe und Mittelwert, `notes` enthält `notEnoughStepDays`. Sonst ergibt der kaufmännisch gerundete Mittelwert: unter 5.000 `sedentary`, bis 7.499 `light`, bis 9.999 `active`, ab 10.000 `veryActive`.

#### Scenario: Genug Schritt-Tage

- **GIVEN** 24 Tage mit durchschnittlich 8.214 Schritten
- **WHEN** die Vorschläge berechnet werden
- **THEN** ist die Stufe `active`

#### Scenario: Zu wenige Schritt-Tage

- **GIVEN** 13 Tage mit Schrittwert
- **WHEN** die Vorschläge berechnet werden
- **THEN** gibt es weder Stufe noch Mittelwert und `notes` enthält `notEnoughStepDays`

### Requirement: Keine Doppelzählung von Geh- und Laufschritten

Vor dem Mittelwert MUST je Tag die Dauer der beendeten Einheiten der Art `Walking` mal 110 und `Running` mal 160 Schritte je Minute von dessen Schritten abgezogen werden, höchstens bis 0. Dabei zählt die erfasste Dauer, ohne die 10- und 180-Minuten-Grenze der Einheiten. HealthKit DARF dafür NICHT abgefragt werden.

#### Scenario: Spaziergang

- **GIVEN** ein Tag mit 6.000 Schritten und 30 Minuten `Walking`
- **WHEN** die Vorschläge berechnet werden
- **THEN** geht der Tag mit 2.700 Schritten in den Mittelwert ein

### Requirement: Vorgeschlagene Einheiten aus Training und Cardio

Je Art (Workouts als `strength`, Cardio nach Sportart) MUST aus Einheiten ab 10 Minuten eine Einheit mit `intensity` `moderate` entstehen; längere als 180 Minuten zählen mit 180. `perWeek` ist Anzahl durch 4, höchstens 21; `minutes` die kaufmännisch gerundete mittlere Dauer. Eine dem Rechner unbekannte Art entfällt mit `unknownKind:<Art>`, eine gekappte Häufigkeit meldet `perWeekCapped:<Art>`.

#### Scenario: Krafttraining

- **GIVEN** 8 beendete Workouts zu je 74 Minuten
- **WHEN** die Vorschläge berechnet werden
- **THEN** gibt es `strength` mit `perWeek` 2, 74 Minuten und `moderate`

#### Scenario: Zu kurz und zu lang

- **GIVEN** je ein Workout mit 5 und mit 240 Minuten
- **WHEN** die Vorschläge berechnet werden
- **THEN** gibt es `strength` mit `perWeek` 0,25 und 180 Minuten

### Requirement: Herleitung der Aktivitätsvorschläge

Server und App MUST zu Stufe und Einheiten gleiche deutsche Herleitungstexte mit deutsch formatierten Zahlen liefern, bei gekappter Häufigkeit mit „Mehr als“. Ohne Stufe gibt es keinen Schritt-Text.

#### Scenario: Texte

- **GIVEN** 24 Tage mit Ø 8.214 Schritten und 8 Krafttrainings zu je 74 Minuten
- **WHEN** die Herleitung angezeigt wird
- **THEN** lautet sie „Ø 8.214 Schritte an 24 Tagen → Aktiv“ und „8 Krafttrainings in 4 Wochen, Ø 74 min“

### Requirement: Datengrundlage der Aktivitätsvorschläge

Quellen MUST die Schritte der Check-ins, beendete, nicht gelöschte Workouts und gespeicherte Cardio-Einheiten sein. Der Server liest nur Daten des angemeldeten Nutzers, mit dem Tag in der übergebenen Zeitzone. Die App liest ihren lokalen Speicher, ohne Netz, mit dem Tag in der Gerätezeitzone, und reicht die gespeicherte Sportart unverändert weiter.

#### Scenario: Zwei Konten

- **GIVEN** zwei Nutzer mit eigenen Check-ins und Trainings
- **WHEN** der Server die Vorschläge für einen liest
- **THEN** fließen nur dessen Daten ein

#### Scenario: Offline

- **GIVEN** lokale Check-ins, Workouts und Cardio-Einheiten ohne Netz
- **WHEN** die App die Vorschläge liest
- **THEN** berechnet sie diese aus dem lokalen Stand
