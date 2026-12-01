## MODIFIED Requirements

### Requirement: Zieltempo, Herkunft und Körperziel in der Herleitung

Sie MUST `rateTargetKgPerWeek` aus der berechneten Anpassung enthalten (`·7/5500` beim Zunehmen, `·7/7700` beim Abnehmen, 0 beim Halten), `inputOrigins` und den Snapshot des Körperziels (`id`, `kind`, Start- und Zielgewicht, Start- und Zieldatum). Gewicht und Körperfett stammen aus `checkIn` oder `manual`, Körperfett auch aus `suggested`; Alltagsstufe, PAL und jede Einheit aus `suggested` oder `manual`; ungenutzte Werte haben keine Herkunft.

#### Scenario: Zieltempo beim Aufbau

- **GIVEN** eine berechnete Anpassung von +259 kcal
- **WHEN** die Herleitung auch mit geänderten kcal gebaut wird
- **THEN** ist `rateTargetKgPerWeek` 259·7/5500, etwa 0,33 kg je Woche

#### Scenario: Richtung passt nicht

- **GIVEN** ein Körperziel „Cut“ und ein Rechner-Ergebnis für Halten
- **WHEN** die Herleitung gebaut wird
- **THEN** gibt es `invalidInput` für `bodyGoal`

#### Scenario: Körperfett aus der Waage

- **GIVEN** eine Rechnung mit Körperfett aus dem Check-in
- **WHEN** die Herleitung gebaut wird
- **THEN** hat Körperfett die Herkunft `checkIn` und die Herleitung ist gültig

### Requirement: Fehlende Angaben im Bedarfsrechner

Fehlen Profilangaben, MUST der Rechner statt eines Ergebnisses „Profil vervollständigen“ zeigen, das „Persönliche Daten“ öffnet. Fehlt ein Gewicht im Check-in, SHALL der Nutzer es im Rechner eintragen. Unter 18 Jahren MUST ein Hinweis statt eines Ergebnisses stehen. Ohne Schritte bleibt die Alltagsstufe ungewählt, ohne Trainings die Liste leer. Gewicht und Körperfett im Rechner MUST nur für die Rechnung gelten.

#### Scenario: Profil fehlt

- **GIVEN** Geburtsdatum, Größe oder Geschlecht fehlen
- **WHEN** der Rechner öffnet
- **THEN** gibt es kein Ergebnis und keine Übernahme, nur „Profil vervollständigen“
- **AND** nach dem Eintragen in „Persönliche Daten“ erscheint das Ergebnis

#### Scenario: Unter 18 Jahren

- **GIVEN** der Nutzer ist 16 Jahre alt
- **WHEN** alle anderen Angaben vorliegen
- **THEN** steht ein Hinweis auf das Mindestalter 18 statt eines Ergebnisses

## ADDED Requirements

### Requirement: Körperfett aus der Waage im Rechner

Körperfett SHALL aus dem neuesten Check-in mit Körperfett vorbelegt sein, wenn er höchstens 30 Tage alt ist und der Wert zwischen 2 und 70 % liegt; sonst bleibt das Feld leer. Die Fußnote MUST den Check-in nennen. Eine geänderte oder geleerte Eingabe gilt. `preview_nutrition_targets` MUST dieselbe Regel anwenden.

#### Scenario: Körperfett aus der Waage vorbelegt

- **GIVEN** der Check-in vom 29.11. hat 80,47 kg und 18,5 % Körperfett
- **WHEN** der Rechner am 30.11. öffnet
- **THEN** steht 18,5 im Feld Körperfett und die Fußnote lautet „Gewicht und Körperfett aus dem Check-in vom 29.11.“

#### Scenario: Alter Waagenwert

- **GIVEN** der neueste Check-in mit Körperfett ist 31 Tage alt
- **WHEN** der Rechner öffnet
- **THEN** bleibt das Feld Körperfett leer
