## ADDED Requirements

### Requirement: Änderung bei Zeit und Strecke

Bei Sätzen auf Zeit oder Strecke SHALL die Spalte Änderung zuerst den Unterschied des Gewichts, dann der Strecke, dann der Dauer und sonst „gleich“ zeigen. Hat nur einer der beiden Sätze eine Strecke, oder haben beide keine und nur einer eine Dauer, MUST dort „–“ stehen.

#### Scenario: Leeres Gegenstück
- **GIVEN** Unterarmstütz mit 45 Sekunden heute und einem Vorwert ohne Werte, dazu ein Satz ohne Werte heute und 45 Sekunden als Vorwert
- **WHEN** die Seite gerendert wird
- **THEN** zeigt die Spalte Änderung bei beiden Sätzen „–“

#### Scenario: Gleiche Strecke mit nur einer Dauer
- **GIVEN** Farmer's Walk heute mit 32 kg über 40 m in 45 Sekunden und vorher mit 32 kg über 40 m ohne Dauer
- **WHEN** die Seite gerendert wird
- **THEN** zeigt die Spalte Änderung „gleich“

#### Scenario: Anderes Gewicht
- **GIVEN** Farmer's Walk heute mit 34 kg für 45 Sekunden und vorher mit 32 kg ohne Dauer und Strecke
- **WHEN** die Seite gerendert wird
- **THEN** zeigt die Spalte Änderung „+2 kg“

## MODIFIED Requirements

### Requirement: Volumenvergleich mit dem letzten gleichen Training

Die Seite eines Trainings mit Plan SHALL je Übung das Volumen der Arbeitssätze im letzten früheren beendeten Training desselben Plans, heute und die Änderung in Prozent zeigen. Ohne Plan, ohne früheres Training oder ohne Übung mit Wiederholungen MUST der Vergleich entfallen; fehlen nur Übungen mit ausgeblendetem Körpergewicht, MUST der Hinweis darauf ohne Tabelle bleiben.

#### Scenario: Vergleich desselben Plans
- **GIVEN** „Push A“ vom 1. Dezember mit 2.000 kg Bankdrücken und heute 2.200 kg aus demselben Plan
- **WHEN** die Seite gerendert wird
- **THEN** zeigt der Vergleich für Bankdrücken 2.000 kg, 2.200 kg und +10 %

#### Scenario: Ohne Plan
- **GIVEN** ein Training ohne Plan
- **WHEN** die Seite gerendert wird
- **THEN** gibt es keinen Volumenvergleich und keinen Befund zum Volumen

#### Scenario: Nur Halte- und Trageübungen
- **GIVEN** ein schon geteiltes Training mit Plan, das nur Unterarmstütz und Farmer's Walk enthält, und ein früheres beendetes Training desselben Plans
- **WHEN** jemand den Link öffnet
- **THEN** gibt es keinen Volumenvergleich und beim Volumen kein „vorher 0 kg“

#### Scenario: Nur ausgeblendete Körpergewichtsübungen
- **GIVEN** ein Training mit Plan nur aus Klimmzügen, geteilt ohne Körpergewicht, und ein früheres beendetes Training desselben Plans
- **WHEN** die Seite gerendert wird
- **THEN** steht unter der Überschrift des Vergleichs nur der Hinweis auf das ausgeblendete Körpergewicht, ohne Tabelle
