## ADDED Requirements

### Requirement: Energie und Aktivitätstyp im Krafttraining-Export

Beim Sichern eines Krafttrainings MUST das Workout als `traditionalStrengthTraining` mit `totalEnergyBurned` gleich der gespeicherten Energie geschrieben werden. Eine eigene Probe aktiver Energie über Start bis Ende MUST die App nur schreiben, wenn die Methode nicht `watch` ist und im Zeitraum keine Energieproben einer Apple Watch liegen, auch nicht aus der ganztägigen Messung. Ohne Energie MUST beides fehlen; eine Änderung von Energie oder Methode MUST das Workout ersetzen.

#### Scenario: Training ohne Uhr
- **GIVEN** ein beendetes Krafttraining mit 200 kcal Methode `met`, keine Uhrproben im Zeitraum
- **WHEN** die App es nach Apple Health sichert
- **THEN** steht ein Krafttraining (`traditionalStrengthTraining`) mit 200 kcal und eine Energieprobe über das Training in Apple Health

#### Scenario: Getragene Uhr
- **GIVEN** ein Krafttraining mit 200 kcal Methode `met`, im Zeitraum liegen Energieproben der Apple Watch
- **WHEN** die App es sichert
- **THEN** trägt das Workout 200 kcal, aber die App schreibt keine eigene Energieprobe

#### Scenario: Methode der Uhr
- **GIVEN** ein Krafttraining mit Methode `watch`
- **WHEN** die App es sichert
- **THEN** trägt das Workout die Energie ohne eigene Energieprobe

#### Scenario: Ohne Energie
- **GIVEN** ein Krafttraining ohne Energie
- **WHEN** die App es sichert
- **THEN** hat das Workout keine Gesamtenergie und es gibt keine Energieprobe
