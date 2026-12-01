## ADDED Requirements

### Requirement: Gespeicherte Herleitung berechneter Ziele

Backend und App MUST die Herleitung eines berechneten Ziels als reine Funktion identisch bauen (Fixture `energy-derivation-record.json`). Sie MUST die unveränderten Rechner-Ergebnisse als `formulaResults` und die übernommenen kcal und Gramm in `results` mit denselben Feldern enthalten, dazu `restDayProteinG` und `restDayFatG`. `results.formulaTdeeKcal` bleibt die Formelbasis. Sie MUST kompakt höchstens 8192 Byte groß sein.

#### Scenario: Ohne Anpassung

- **GIVEN** das Ergebnis des Genau-Modus mit Krafttraining beim Aufbau
- **WHEN** die Herleitung ohne Anpassung gebaut wird
- **THEN** nennen `formulaResults` und `results` je 2.730 und 3.138 kcal, `adjustedByUser` ist falsch und `userAdjustment` fehlt

#### Scenario: Größter Fall

- **GIVEN** 16 Einheiten, Körperfett und eine Anpassung beider Tage
- **WHEN** die Herleitung gebaut wird
- **THEN** bleibt sie unter der Hälfte des Limits einer Zielphase

### Requirement: Angepasste Ziele in der Herleitung

Geänderte Werte MUST auf zwei Nachkommastellen erhalten bleiben. Unverändertes Protein und Fett bleiben wie berechnet, unveränderte Kohlenhydrate sind `floor((kcal − 4·Protein − 9·Fett) / 4)`. Jeder Wert MUST über 0 und im Tageslimit liegen. Weicht ein Wert ab, MUST es `adjustedByUser`, `userAdjustment` mit `original` und `final` je Tag und einen Zusatz „angepasst“ in der Begründung (höchstens 500 Zeichen) geben.

#### Scenario: Nur kcal geändert

- **GIVEN** 3.138 und 2.730 kcal mit 161 g Protein und 76 g Fett
- **WHEN** der Nutzer 3.300 und 2.800 kcal übernimmt
- **THEN** bleiben Protein und Fett, die Kohlenhydrate sind 493 und 368 g, und die Begründung endet mit „angepasst: Trainingstag 3.300, Ruhetag 2.800 kcal“

#### Scenario: Makros ausdrücklich geändert

- **WHEN** der Nutzer am Ruhetag 90 g Fett und 300 g Kohlenhydrate einträgt
- **THEN** bleiben genau diese Werte erhalten

#### Scenario: Ungültige Werte

- **WHEN** ein Makro 0 g ist, ein Wert über dem Tageslimit liegt oder Protein und Fett keine Kohlenhydrate übrig lassen
- **THEN** gibt es keine Herleitung, sondern `invalidInput` mit den Feldern oder `macrosExceedEnergy`

### Requirement: Zieltempo, Herkunft und Körperziel in der Herleitung

Sie MUST `rateTargetKgPerWeek` aus der berechneten Anpassung enthalten (`·7/5500` beim Zunehmen, `·7/7700` beim Abnehmen, 0 beim Halten), `inputOrigins` und den Snapshot des Körperziels (`id`, `kind`, Start- und Zielgewicht, Start- und Zieldatum). Das Gewicht stammt aus `checkIn` oder `manual`, Körperfett, Alltagsstufe, PAL und jede Einheit aus `suggested` oder `manual`; ungenutzte Werte haben keine Herkunft.

#### Scenario: Zieltempo beim Aufbau

- **GIVEN** eine berechnete Anpassung von +259 kcal
- **WHEN** die Herleitung auch mit geänderten kcal gebaut wird
- **THEN** ist `rateTargetKgPerWeek` 259·7/5500, etwa 0,33 kg je Woche

#### Scenario: Richtung passt nicht

- **GIVEN** ein Körperziel „Cut“ und ein Rechner-Ergebnis für Halten
- **WHEN** die Herleitung gebaut wird
- **THEN** gibt es `invalidInput` für `bodyGoal`
