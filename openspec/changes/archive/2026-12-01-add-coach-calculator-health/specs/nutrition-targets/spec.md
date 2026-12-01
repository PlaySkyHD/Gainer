## MODIFIED Requirements

### Requirement: Eingaben des Bedarfsrechners

Die Eingabe MUST `sex` (`male`, `female`), `birthDate`, Stichtag `onDate`, `heightCm`, `weightKg`, `mode` (`quick`, `detailed`) und `goal` (`lose`, `maintain`, `gain`) enthalten, außer beim Halten `rate` (`slow`, `moderate`, `fast`) oder stattdessen `customRatePercent`. `quick` verlangt `palLevel`, `detailed` `dailyActivityLevel`. Optional: `bodyFatPercent`, `proteinGPerKg` (Standard 2,0). Beim Halten MUST Rate und eigenes Tempo ignoriert werden, im Genau-Modus `palLevel`.

#### Scenario: Pflichtwerte fehlen

- **GIVEN** der Schnell-Modus ohne Gewicht und Aktivitätsstufe beim Abnehmen ohne Rate
- **WHEN** der Bedarf berechnet wird
- **THEN** gibt es den Fehler `missingInput` mit `weightKg`, `palLevel` und `rate` und kein Ergebnis

#### Scenario: Eigenes Tempo statt Rate

- **GIVEN** eine Diät mit `customRatePercent` 25 und ohne `rate`
- **WHEN** der Bedarf berechnet wird
- **THEN** fehlt kein Wert, `inputs.rate` ist null und `inputs.customRatePercent` 25

### Requirement: Kalorienziele je Tagesart

Die Anpassung MUST `round(Gesamtumsatz · Rate / 100)` sein: Abnehmen −10, −15, −20 %, Zunehmen +5, +10, +15 % (`slow`, `moderate`, `fast`), mit eigenem Tempo −`customRatePercent` bzw. +`customRatePercent`, Halten 0. Schnell: einziges Ziel `round(Gesamtumsatz) + Anpassung` in den Trainingstag-Feldern, Ruhetag- und Sportfelder leer. Genau: Ruhetag `round(Ruhetag-Umsatz) + Anpassung`, Trainingstag `round(Ruhetag-Umsatz + typische Einheit) + Anpassung`.

#### Scenario: Genau-Modus ohne Einheiten

- **GIVEN** der Genau-Modus ohne Einheiten oder nur mit Einheiten mit `perWeek` 0
- **WHEN** der Bedarf berechnet wird
- **THEN** sind Sport je Tag und typische Einheit 0 und Ruhetag- und Trainingstag-Ziel gleich

#### Scenario: Eigenes Tempo von 25 %

- **GIVEN** 2.486 kcal Gesamtumsatz im Genau-Modus ohne Sport und `customRatePercent` 25 beim Abnehmen
- **WHEN** der Bedarf berechnet wird
- **THEN** ist `ratePercent` −25, die Anpassung −621 kcal und das Ziel 1.865 kcal

### Requirement: Zieltempo, Herkunft und Körperziel in der Herleitung

Sie MUST `rateTargetKgPerWeek` aus der berechneten Anpassung enthalten (`·7/5500` beim Zunehmen, `·7/7700` beim Abnehmen, 0 beim Halten), `inputOrigins` und den Snapshot des Körperziels (`id`, `kind`, Start- und Zielgewicht, Start- und Zieldatum). Gewicht: `checkIn` oder `manual`; Körperfett: `checkIn`, `suggested` oder `manual`; Alltagsstufe und PAL: `suggested`, `manual` oder `previousTarget`; Einheiten: `suggested` oder `manual`. Ungenutzte Werte haben keine Herkunft.

#### Scenario: Zieltempo beim Aufbau

- **GIVEN** eine berechnete Anpassung von +259 kcal
- **WHEN** die Herleitung auch mit geänderten kcal gebaut wird
- **THEN** ist `rateTargetKgPerWeek` 259·7/5500, etwa 0,33 kg je Woche

#### Scenario: Richtung passt nicht

- **GIVEN** ein Körperziel „Cut“ und ein Rechner-Ergebnis für Halten
- **WHEN** die Herleitung gebaut wird
- **THEN** gibt es `invalidInput` für `bodyGoal`

#### Scenario: Vorheriges Ziel nur für Stufen

- **GIVEN** `previousTarget` als Herkunft von Gewicht, Körperfett und einer Einheit
- **WHEN** die Herleitung gebaut wird
- **THEN** gibt es `invalidInput` für `inputOrigins.weightKg`, `inputOrigins.bodyFatPercent` und `inputOrigins.sessions`

### Requirement: Auslöser der Neuberechnung

Körperziel: andere Art, anderes Zielgewicht oder Zieldatum als im Snapshot; ID, Startwerte und Anzeigedaten zählen nicht. Gewicht: Ø der Check-ins von heute und den 6 Tagen davor (je Tag ein Wert) gegenüber der Berechnung, ab 2 kg oder 2,5 %; ohne Werte entfällt er. Gesamtumsatz: Neuberechnung mit aktuellem Profil und neuestem Check-in, ab 75 kcal oder 3 %. Alltagsstufe: eine vorgeschlagene weicht vom aktuellen Vorschlag ab. Vergleiche MUST in ganzen Hundertsteln gelten.

#### Scenario: Gewicht an der Grenze

- **GIVEN** 80,47 kg in der Herleitung
- **WHEN** das Ø-Gewicht 78,48 kg ist
- **THEN** gibt es keinen Hinweis, bei 78,47 kg (−2,00 kg) den Grund Gewicht

#### Scenario: Gesamtumsatz an der Grenze

- **GIVEN** 2.587 kcal Gesamtumsatz mit 2 × 75 min Krafttraining als Vorschlag
- **WHEN** der aktuelle Vorschlag 3 × pro Woche nennt (2.646 kcal, +59)
- **THEN** gibt es keinen Hinweis, bei 4 × (2.704 kcal, +117) den Grund Gesamtumsatz

#### Scenario: Körperziel unter gleicher ID geändert

- **GIVEN** dieselbe Körperziel-ID mit 87 statt 85 kg Zielgewicht
- **WHEN** die Zielphase einen Tag alt ist
- **THEN** lautet der Grund „Dein Körperziel hat sich geändert.“

#### Scenario: Gleiches Körperziel neu angelegt

- **GIVEN** ein neues Körperziel mit neuer ID, neuem Startgewicht und Startdatum, aber gleicher Art, gleichem Zielgewicht und Zieldatum
- **WHEN** die Zielphase fünf Tage alt ist
- **THEN** gibt es keinen Hinweis, und ein ausgeblendeter Hinweis bleibt ausgeblendet

## ADDED Requirements

### Requirement: Eigenes Tempo

`customRatePercent` MUST eine ganze Zahl sein: beim Abnehmen 1 bis 40, beim Zunehmen 1 bis 15 (höchstens die Stufe `fast`); zusammen mit `rate` ist es ungültig. `fastRate` gilt auch für ein eigenes Tempo ab 20 % beim Abnehmen und 15 % beim Zunehmen. Die Begründung nennt „eigenes Tempo“.

#### Scenario: Aufbau über der Stufe schnell

- **WHEN** `customRatePercent` 16 beim Zunehmen berechnet wird
- **THEN** gibt es `invalidInput` für `customRatePercent`

### Requirement: Verlustgrenze für ein eigenes Tempo

Plant ein eigenes Tempo beim Abnehmen mehr als 1 % des Körpergewichts je Woche (|Anpassung| · 7 / 7700 > 0,01 · Gewicht), MUST der Rechner mit `rateAboveLimit` und dem höchsten ganzen Prozentwert ablehnen, der die Grenze einhält. Die festen Stufen MUST unverändert rechnen und behalten nur die Warnung `cutAboveOnePercentPerWeek`.

#### Scenario: Über der Grenze

- **GIVEN** 81,5 kg, 2.486 kcal Gesamtumsatz und `customRatePercent` 40 beim Abnehmen
- **WHEN** der Bedarf berechnet wird
- **THEN** gibt es `rateAboveLimit` für `customRatePercent` mit höchstens 36 % und kein Ergebnis
