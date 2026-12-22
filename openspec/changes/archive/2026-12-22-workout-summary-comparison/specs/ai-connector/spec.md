# ai-connector

## ADDED Requirements

### Requirement: Vergleich in der Trainingszusammenfassung

`get_workout_summary` SHALL je Übung zum besten Satz den Vorwert mit Training und Datum, die Änderung von Gewicht und Wiederholungen und die Richtung liefern, gerechnet wie in der App. Ohne früheres Training MUST der Vorwert fehlen.

#### Scenario: Vergleich nur aus eigenen Daten
- **GIVEN** Nutzer A drückte morgens 100 kg × 5 und abends 105 kg × 5, Nutzer B hat eigene Trainings mit derselben Übung
- **WHEN** die verbundene App von A `get_workout_summary` für beide Trainings und für ein Training von B aufruft
- **THEN** nennt das Abendtraining als Vorwert das Morgentraining mit 100 kg × 5, +5 kg, 0 Wdh. und Richtung `Up`, das Morgentraining hat keinen Vorwert, und das Training von B bleibt „nicht gefunden“
