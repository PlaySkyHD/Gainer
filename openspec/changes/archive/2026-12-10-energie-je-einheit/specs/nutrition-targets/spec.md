## ADDED Requirements

### Requirement: Gemeinsame Netto-Regel für Einheiten

Die Energie je Trainingseinheit (`training-session` „Energie je Einheit“) MUST dieselbe Netto-Regel wie „Netto-Energie des Sports“ nutzen: Stunden · max(0, Brutto je Stunde − Grundumsatz/24), Grundumsatz nach Mifflin 1990 und die MET-Tabelle dieses Bedarfsrechners. Die Energie einzelner Einheiten MUST NOT in Kalorienziele, Tagesarten oder die Herleitung einfließen.

#### Scenario: Krafttraining wie im Bedarfsrechner
- **GIVEN** ein Mann, 35 Jahre, 180 cm, 80 kg und 58 Minuten Kraft (3,5 MET)
- **WHEN** die Einheit geschätzt wird
- **THEN** ist die Energie 58/60 · max(0, 3,5·80 − 1755/24) = 200 kcal

#### Scenario: Ziele bleiben
- **GIVEN** ein Tag mit einer Einheit von 200 kcal
- **WHEN** der Nutzer seine Kalorienziele ansieht
- **THEN** sind sie unverändert
