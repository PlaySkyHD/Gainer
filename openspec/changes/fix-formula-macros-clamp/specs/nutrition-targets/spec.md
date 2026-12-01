## MODIFIED Requirements

### Requirement: Beobachteter Gesamtumsatz im Bedarfsrechner

Backend und App MUST `kcal-calc-v1` optional mit einem beobachteten Wert identisch mischen (Fixture `energy-calculator.json`): `effektiv = Formel · (1 − Gewicht) + beobachtet · Gewicht`, Ruhetag-Umsatz um denselben Betrag verschoben, Anpassung, Ziele und Makros vom effektiven Wert. `formulaResults` MUST rein bleiben, nur ihre Kohlenhydrate MUST ohne Rest 0 g nennen; `macrosExceedEnergy` MUST allein der effektive Wert auslösen. `tdeeSource` ist `blended`, `observed` nennt Fenster, Wert, Gewicht, Formel- und Mischwert. Die App mischt nur online mit den aktuellen Eingaben.

#### Scenario: Mischung mit Ruhetag

- **GIVEN** Formel 2.600 kcal mit Ruhetag-Umsatz 2.400 und typischer Einheit 700 kcal, Aufbau +10 %
- **WHEN** mit beobachteten 2.400 kcal und Gewicht 0,5 gerechnet wird
- **THEN** ist der Gesamtumsatz 2.500 kcal, das Ruhetag-Ziel 2.550 und das Trainingstag-Ziel 3.250 kcal, die Differenz bleibt 700

#### Scenario: Fall 4 gemischt

- **GIVEN** Fall 4 des Rechners (Formel 2.587 kcal)
- **WHEN** mit 2.566 kcal und Gewicht 0,69 gerechnet wird
- **THEN** nennen `results` 2.573 kcal, 2.713 und 3.121 kcal, `formulaResults` weiter 2.587, 2.730 und 3.138 kcal

#### Scenario: Offline

- **GIVEN** keine Verbindung
- **WHEN** der Nutzer den Rechner öffnet
- **THEN** rechnet er mit der reinen Formel, ohne Fehlermeldung

#### Scenario: Formel ohne Kohlenhydrate

- **GIVEN** eine Formel mit Ruhetag-Ziel 1.838 kcal, 286 g Eiweiß und 104 g Fett
- **WHEN** mit beobachteten 3.600 kcal und Gewicht 0,7 gerechnet wird
- **THEN** nennen `results` 2.355 und 3.062 kcal mit 68 und 245 g Kohlenhydraten, `formulaResults` 1.838 und 2.545 kcal mit 0 und 116 g, ohne Fehler

#### Scenario: Gemischter Wert ohne Kohlenhydrate

- **GIVEN** dieselbe Person
- **WHEN** mit beobachteten 2.000 kcal und Gewicht 0,7 gerechnet wird (Ruhetag 1.459 kcal)
- **THEN** scheitert die Rechnung mit `macrosExceedEnergy`
