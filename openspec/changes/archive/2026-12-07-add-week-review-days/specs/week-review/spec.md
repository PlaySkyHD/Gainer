## MODIFIED Requirements

### Requirement: Kennzahlen der Woche

Das System SHALL für eine Woche von Montag bis Sonntag (lokale Kalendertage) nach `week-review-v2` je Bereich Kennzahlen rechnen: Training, Ernährung, Gewicht, Cardio, Schritte und Wasser. Ein Bereich ohne Daten in der Woche MUST `null` sein, nie 0. Durchschnitte MUST nur über Tage mit Wert laufen und ganzzahlig kaufmännisch gerundet sein, Gewicht auf 0,1 in der Kontoeinheit. Die Berechnung MUST ohne Sprachmodell erfolgen.

#### Scenario: Fehlende Ernährungstage
- **GIVEN** in der Woche fünf Tage mit Ernährungseinträgen mit 2.000, 2.100, 2.200, 1.900 und 2.300 kcal
- **WHEN** die Wochenrückschau berechnet wird
- **THEN** ist die Ernährung „5 von 7 Tagen erfasst“ mit Ø 2.100 kcal

#### Scenario: Bereich ohne Daten
- **GIVEN** eine Woche ohne Cardio-Einheit
- **WHEN** die Wochenrückschau berechnet wird
- **THEN** ist der Bereich Cardio `null` und das Sheet zeigt dort „Keine Daten“

### Requirement: Gleiche Wochenrückschau in App und Server

App und Server MUST für jeden Fall der Fixture `contracts/fixtures/week-review.json` (Version `week-review-v2`) dieselben Kennzahlen, Tageswerte und Sätze liefern. Die Fixture SHALL volle Woche, fehlende Tage, Ruhetag-Ziel, Grenzen ±10 % und 90 %, Vorwoche ohne Volumen, erste Ausführung, Gleichstand, Gewicht in nur einer Woche, Zeitumstellung und eine Woche ohne Daten abdecken.

#### Scenario: Fixture der Wochenrückschau
- **GIVEN** die Fixture `week-review.json`
- **WHEN** die Tests der App und des Servers sie berechnen
- **THEN** ergeben beide dieselben Kennzahlen, Tageswerte und Sätze

## ADDED Requirements

### Requirement: Tageswerte der Woche

Die Rückschau SHALL `days` mit genau sieben Tagen Montag bis Sonntag liefern: Datum, Trainings (wie `training.workouts`, 0 = keines), kcal und Protein ganzzahlig, Status Kalorien und Protein (`hit`, `missed`, `noTarget`, Regeln wie die Wochenzählung), Schritte (höherer Wert, 0 ist ein Wert) und Cardiominuten (Sekunden je Starttag, halbe Minute rundet auf). Ohne Eintrag MUST der Wert `null` sein, nie 0.

#### Scenario: Tag ohne Ernährungseintrag
- **GIVEN** ein Tag der Woche ohne Ernährungseintrag
- **WHEN** die Wochenrückschau berechnet wird
- **THEN** sind an diesem Tag `kilocalories`, `proteinGrams`, `calories` und `protein` `null`

#### Scenario: Zwei Trainings an einem Tag
- **GIVEN** zwei beendete Krafttrainings am selben lokalen Tag
- **WHEN** die Wochenrückschau berechnet wird
- **THEN** hat dieser Tag `workouts` 2 und zählt einmal in `trainingDays`

#### Scenario: Fehlendes Protein bei Proteinziel
- **GIVEN** ein Ernährungstag ohne Proteinangabe und ein Proteinziel an diesem Tag
- **WHEN** die Wochenrückschau berechnet wird
- **THEN** ist `protein` an diesem Tag `missed` und `proteinGrams` `null`

#### Scenario: Ernährungstag ohne Ziel
- **GIVEN** ein Ernährungstag ohne gültige Zielversion
- **WHEN** die Wochenrückschau berechnet wird
- **THEN** sind `calories` und `protein` an diesem Tag `noTarget`

#### Scenario: Konsistenz mit den Wochenwerten
- **GIVEN** eine beliebige Woche
- **WHEN** die Wochenrückschau berechnet wird
- **THEN** ist die Zahl der Tage mit `workouts > 0` gleich `trainingDays`, mit `calories` `hit` gleich `caloriesHitDays`, mit `calories` `hit` oder `missed` gleich `caloriesTargetDays` (Protein ebenso), mit Schritten gleich `steps.days` und mit kcal gleich `loggedDays`
