# training-statistics

## ADDED Requirements

### Requirement: Vergleich mit dem letzten Mal

Je Übung eines beendeten Trainings SHALL das System den besten Satz mit dem besten Satz des letzten früheren gezählten Trainings vergleichen, in dem die Übung einen erfassten Satz hat. Gewichte und 1RM MUST vor dem Vergleich kaufmännisch auf 2 Stellen gerundet werden. Die Richtung folgt 1RM, dann Gewicht, dann Wiederholungen. Fehlt das Körpergewicht in genau einem der Trainings, MUST die Änderung fehlen. App und Server MUST gleich rechnen.

#### Scenario: Mehr Gewicht
- **GIVEN** Kniebeugen am 10. Oktober mit 125 kg × 6 und heute mit 130 kg × 6
- **WHEN** das System das heutige Training zusammenfasst
- **THEN** ist die Änderung +5 kg und 0 Wdh., die Richtung aufwärts (1RM 156 statt 150 kg)

#### Scenario: Mehr Gewicht, weniger Kraft
- **GIVEN** eine Übung zuvor mit 125 kg × 10 und heute mit 130 kg × 6
- **WHEN** das System das heutige Training zusammenfasst
- **THEN** ist die Änderung +5 kg und −4 Wdh., die Richtung abwärts (1RM 156 statt 166,67 kg)

#### Scenario: Was als letztes Mal zählt
- **GIVEN** zwischen dem Training mit 60 kg × 12 und heute liegen ein Training nur mit Aufwärmsätzen der Übung, ein gelöschtes und ein laufendes; ein weiteres begann später als das heutige
- **WHEN** das System das heutige Training zusammenfasst
- **THEN** ist der Vorwert 60 kg × 12

#### Scenario: Übung in zwei Blöcken
- **GIVEN** eine Übung steht heute in zwei Blöcken mit 80 kg × 8 und 90 kg × 5
- **WHEN** das System das heutige Training zusammenfasst
- **THEN** erscheint sie einmal mit 90 kg × 5 (1RM 105 statt 101,33 kg)

#### Scenario: Körpergewicht fehlt nur beim letzten Mal
- **GIVEN** Klimmzüge ohne Zusatz, zuvor 10 Wdh. ohne Check-in und heute 10 Wdh. mit 80 kg Körpergewicht
- **WHEN** das System das heutige Training zusammenfasst
- **THEN** nennt es den Vorwert, aber weder Änderung noch Richtung
