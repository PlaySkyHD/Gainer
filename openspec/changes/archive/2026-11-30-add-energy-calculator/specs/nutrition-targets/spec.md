## ADDED Requirements

### Requirement: Bedarfsrechner kcal-calc-v1

Backend und App MUST den Bedarfsrechner `kcal-calc-v1` als reine Funktion ohne Datenbank, Oberfläche und Netzwerk mit identischen Ergebnissen berechnen; beide prüfen `contracts/fixtures/energy-calculator.json`. Die Funktion DARF selbst keine Zielwerte anlegen, speichern oder anzeigen. Intern MUST sie ungerundet rechnen und nur ausgegebene kcal und Gramm runden, halbe Werte weg von null.

#### Scenario: Schnell-Modus beim Halten

- **GIVEN** ein Mann, 30 Jahre, 80 kg, 180 cm, Schnell-Modus mit `moderate` und Ziel Halten
- **WHEN** der Bedarf berechnet wird
- **THEN** sind der Grundumsatz 1.780 kcal, der Harris-Benedict-Vergleich 1.858 kcal, Gesamtumsatz und Ziel 2.759 kcal, und es gibt kein Ruhetag-Ziel

#### Scenario: Genau-Modus mit Krafttraining beim Aufbau

- **GIVEN** ein Mann, 22 Jahre, 180,9 cm, 80,47 kg, überwiegend sitzend, 2 × 75 Minuten Krafttraining moderat, Zunehmen moderat
- **WHEN** der Bedarf berechnet wird
- **THEN** sind der Grundumsatz 1.830, der Ruhetag-Umsatz 2.471, der Sport je Tag 116, die typische Einheit 408 und der Gesamtumsatz 2.587 kcal
- **AND** die Anpassung ist +259 kcal, das Ruhetag-Ziel 2.730 und das Trainingstag-Ziel 3.138 kcal mit 161 g Protein, 76 g Fett und 350 bzw. 452 g Kohlenhydraten

#### Scenario: Wert genau zwischen zwei Zahlen

- **GIVEN** ein Gesamtumsatz von genau 2.310 kcal und eine Rate von −15 %
- **WHEN** die Anpassung −346,5 kcal gerundet wird
- **THEN** ist sie −347 kcal

### Requirement: Eingaben des Bedarfsrechners

Die Eingabe MUST `sex` (`male`, `female`), `birthDate`, Stichtag `onDate`, `heightCm`, `weightKg`, `mode` (`quick`, `detailed`) und `goal` (`lose`, `maintain`, `gain`) enthalten, außer beim Halten `rate` (`slow`, `moderate`, `fast`). `quick` verlangt `palLevel`, `detailed` `dailyActivityLevel`. Optional sind `bodyFatPercent` und `proteinGPerKg` (Standard 2,0). Beim Halten MUST `rate` vollständig ignoriert werden, im Genau-Modus `palLevel`.

#### Scenario: Pflichtwerte fehlen

- **GIVEN** der Schnell-Modus ohne Gewicht und Aktivitätsstufe beim Abnehmen ohne Rate
- **WHEN** der Bedarf berechnet wird
- **THEN** gibt es den Fehler `missingInput` mit `weightKg`, `palLevel` und `rate` und kein Ergebnis

### Requirement: Grenzen der Eingaben des Bedarfsrechners

Zahlen MUST endlich sein: `heightCm` 100 bis 250, `weightKg` über 0 bis 1.000 (Obergrenze der Körpererfassung), `bodyFatPercent` 2 bis 70, `proteinGPerKg` 1,6 bis 2,2. `onDate` ist ein gültiger lokaler Kalendertag, `birthDate` DARF NICHT danach liegen. Unzulässige Werte MUST mit `invalidInput` und Feldnamen abgelehnt statt gekürzt werden; ein Ergebnis DARF weder NaN noch unendliche Werte enthalten.

#### Scenario: Größe unter der Grenze

- **GIVEN** eine Größe von 99 cm bei sonst gültigen Angaben
- **WHEN** der Bedarf berechnet wird
- **THEN** gibt es den Fehler `invalidInput` mit `heightCm` und kein Ergebnis

#### Scenario: Geburtsdatum nach dem Stichtag

- **GIVEN** ein Geburtsdatum einen Tag nach dem Stichtag
- **WHEN** der Bedarf berechnet wird
- **THEN** gibt es den Fehler `invalidInput` mit `birthDate`

### Requirement: Einheiten des Bedarfsrechners

Im Genau-Modus MUST `sessions` höchstens 16 Einträge haben, je mit bekanntem `kind` (siehe MET-Werte), `perWeek` 0 bis 21 mit höchstens zwei Nachkommastellen, `minutes` 5 bis 180 und `intensity` (`light`, `moderate`, `high`), sonst `invalidInput` mit `sessions`. Eine Art DARF mehrfach vorkommen. Gültige Einträge mit `perWeek` 0 MUST in Rechnung und `inputs` fehlen. Der Schnell-Modus ignoriert die Liste ungeprüft. Die Arten gelten unabhängig von den erfassbaren Cardio-Arten.

#### Scenario: Unbekannte Art

- **GIVEN** der Genau-Modus mit einer Einheit der Art `Yoga`
- **WHEN** der Bedarf berechnet wird
- **THEN** gibt es den Fehler `invalidInput` mit `sessions`

#### Scenario: Zu viele Einträge

- **GIVEN** der Genau-Modus mit 17 Einträgen, davon 16 mit `perWeek` 0
- **WHEN** der Bedarf berechnet wird
- **THEN** gibt es den Fehler `invalidInput` mit `sessions`

#### Scenario: Drei Nachkommastellen

- **GIVEN** eine Einheit mit `perWeek` 1,234
- **WHEN** der Bedarf berechnet wird
- **THEN** gibt es den Fehler `invalidInput` mit `sessions`, ohne den Wert zu runden

### Requirement: Fehler des Bedarfsrechners

Der Rechner MUST in dieser Reihenfolge prüfen und ohne Ergebnis abbrechen: fehlende Pflichtwerte (`missingInput` mit Feldnamen), unzulässige Werte (`invalidInput` mit Feldnamen), unter 18 ganze Jahre am Stichtag (`ageBelow18`), negative Kohlenhydrate (`macrosExceedEnergy`).

#### Scenario: Unter 18 Jahren

- **GIVEN** die Angaben des Genau-Modus mit Krafttraining und einem Alter von 17 Jahren
- **WHEN** der Bedarf berechnet wird
- **THEN** gibt es den Fehler `ageBelow18` und kein Ergebnis

### Requirement: Grundumsatz mit Vergleichswerten

Der Grundumsatz MUST nach Mifflin-St Jeor `10·kg + 6,25·cm − 5·Alter + 5` (männlich) bzw. `− 161` (weiblich) sein. Nur zum Vergleich dienen Harris-Benedict, männlich `66,47 + 13,7·kg + 5·cm − 6,8·Alter`, weiblich `665,1 + 9,6·kg + 1,8·cm − 4,78·Alter`, und mit Körperfett Katch-McArdle `370 + 21,6·kg·(1 − KF/100)`.

#### Scenario: Körperfett ändert das Ergebnis nicht

- **GIVEN** die Angaben des Genau-Modus mit Krafttraining und 15 % Körperfett
- **WHEN** der Bedarf berechnet wird
- **THEN** ist der Katch-McArdle-Vergleich 1.847 kcal und alle Ziele bleiben gleich

### Requirement: Gesamtumsatz

Der Gesamtumsatz MUST im Schnell-Modus Grundumsatz × PAL sein (`sedentary` 1,20, `light` 1,375, `moderate` 1,55, `very` 1,725, `extreme` 1,90). Im Genau-Modus ist er Ruhetag-Umsatz plus Sport je Tag; der Ruhetag-Umsatz ist Grundumsatz × `sedentary` 1,35, `light` 1,45, `active` 1,55 oder `veryActive` 1,65.

#### Scenario: Frau mit sitzendem Alltag

- **GIVEN** eine Frau, 30 Jahre, 60 kg, 165 cm, Schnell-Modus mit `sedentary` und Ziel Halten
- **WHEN** der Bedarf berechnet wird
- **THEN** sind der Grundumsatz 1.320 und der Gesamtumsatz 1.584 kcal

### Requirement: Netto-Energie des Sports

Der Netto-Sport einer Einheit MUST `Stunden · max(0, MET·kg − Grundumsatz/24)` sein, der Sport je Tag `Σ(perWeek · Netto-Sport) / 7` und die typische Einheit der nach `perWeek` gewichtete Durchschnitt. Ist die Summe von `perWeek` 0, sind beide exakt 0.

#### Scenario: Gemischtes Training

- **GIVEN** eine Frau, 30 Jahre, 60 kg, 165 cm, 3 × 40 Minuten Laufen moderat und 1,5 × 60 Minuten Kraft leicht je Woche
- **WHEN** der Bedarf berechnet wird
- **THEN** sind der Sport je Tag 177 und die typische Einheit 275 kcal

### Requirement: MET-Werte des Bedarfsrechners

Die MET-Werte (2024 Adult Compendium of Physical Activities) MUST je leicht / moderat / hoch gelten; Näherungen ohne Compendium-Code sind im Code markiert:

| kind | MET |
|---|---|
| `strength` | 3,5 / 5,0 / 6,0 |
| `IndoorCycling` | 4,0 / 6,8 / 10,3 |
| `Running` | 8,5 / 9,3 / 11,8 |
| `Walking` | 3,0 / 3,8 / 4,8 |
| `Rowing`, `SkiErgometer`* | 5,0 / 7,3 / 11,0 |
| `Elliptical`*, `StairStepper`* | 5,0 / 7,0 / 9,0 |

\* Näherung

#### Scenario: Näherung für den Skiergometer

- **GIVEN** zwei sonst gleiche Eingaben mit `Rowing` und `SkiErgometer`
- **WHEN** der Bedarf berechnet wird
- **THEN** sind die Ergebniswerte gleich

### Requirement: Kalorienziele je Tagesart

Die Anpassung MUST `round(Gesamtumsatz · Rate / 100)` sein: Abnehmen −10, −15, −20 %, Zunehmen +5, +10, +15 % (`slow`, `moderate`, `fast`), Halten 0. Schnell: einziges Ziel `round(Gesamtumsatz) + Anpassung` in den Trainingstag-Feldern, Ruhetag- und Sportfelder leer. Genau: Ruhetag `round(Ruhetag-Umsatz) + Anpassung`, Trainingstag `round(Ruhetag-Umsatz + typische Einheit) + Anpassung`.

#### Scenario: Genau-Modus ohne Einheiten

- **GIVEN** der Genau-Modus ohne Einheiten oder nur mit Einheiten mit `perWeek` 0
- **WHEN** der Bedarf berechnet wird
- **THEN** sind Sport je Tag und typische Einheit 0 und Ruhetag- und Trainingstag-Ziel gleich

### Requirement: Tagesarten als Näherung

Mehr als eine Einheit je Tag MUST zulässig sein. Ruhetag und Trainingstag sind dabei nur eine Näherung: Die tatsächliche Wochenbilanz hängt von der Verteilung der Einheiten ab und DARF NICHT als exakt zugesichert werden.

#### Scenario: Mehr als sieben Einheiten je Woche

- **GIVEN** der Genau-Modus mit zusammen mehr als 7 Einheiten je Woche
- **WHEN** der Bedarf berechnet wird
- **THEN** gibt es wie sonst ein Ruhetag- und ein Trainingstag-Ziel

### Requirement: Makroziele des Bedarfsrechners

Protein `round(proteinGPerKg · kg)` und Fett `round(max(0,8·kg, 0,25 · niedrigeres Ziel / 9))` MUST an beiden Tagen gelten. Die Kohlenhydrate sind je Tag `floor((kcal − 4·Protein − 9·Fett) / 4)` mit den gerundeten Grammwerten.

#### Scenario: Makros übersteigen das Ziel

- **GIVEN** ein Kalorienziel, das kleiner ist als die Energie aus Protein und Fett
- **WHEN** der Bedarf berechnet wird
- **THEN** gibt es den Fehler `macrosExceedEnergy`

### Requirement: Warnungen des Bedarfsrechners

Warnungen DÜRFEN kein Ergebnis verhindern. Der Rechner MUST `fastRate` bei schneller Rate melden, `cutAboveOnePercentPerWeek` nur beim Abnehmen mit `|Anpassung|·7/7700 > 0,01·kg` und `gainAboveHalfPercentPerWeek` nur beim Zunehmen mit `Anpassung·7/5500 > 0,005·kg`. Beim Halten MUST er keine dieser Warnungen melden.

#### Scenario: Schneller Aufbau

- **GIVEN** ein Mann, 30 Jahre, 80 kg, 180 cm, Schnell-Modus `moderate`, Zunehmen `fast`
- **WHEN** der Bedarf berechnet wird
- **THEN** ist die Anpassung +414 kcal mit den Warnungen `fastRate` und `gainAboveHalfPercentPerWeek`

#### Scenario: Halten mit angegebener Rate

- **GIVEN** das Ziel Halten mit der Rate `fast`
- **WHEN** der Bedarf berechnet wird
- **THEN** gibt es keine Warnung und `inputs.rate` ist leer

### Requirement: Herleitung des Bedarfsrechners

Das Ergebnis MUST `algorithmVersion`, die genutzten `inputs` (ungenutzte leer), `results`, `warnings` und `sources` enthalten, in Backend und App mit gleichen Feldnamen in gleicher Reihenfolge. Rein berechnet gleicht `results.formulaTdeeKcal` dem `results.tdeeKcal`, und `results.tdeeSource` ist `formula`. Eine deutsch formatierte Kurzbegründung aus der Herleitung MUST höchstens 500 Zeichen lang sein.

#### Scenario: Kurzbegründung

- **GIVEN** die Herleitung des Genau-Modus mit Krafttraining
- **WHEN** die Kurzbegründung erzeugt wird
- **THEN** lautet sie „Mifflin-St Jeor 1.830 · Alltag ×1,35 + Sport 116 · +10 % (Aufbau, moderat)“

### Requirement: Quellen der Herleitung

`sources` MUST immer „Mifflin 1990“ nennen, im Genau-Modus zusätzlich „NASEM 2023“ und „Herrmann 2024“, beim Zunehmen „Iraki 2019“ und „Helms 2023“, beim Abnehmen „Helms 2014“ und „Garthe 2011“ und mit Körperfett „Katch-McArdle“, in dieser Reihenfolge.

#### Scenario: Aufbau im Genau-Modus

- **GIVEN** der Genau-Modus beim Zunehmen ohne Körperfett
- **WHEN** der Bedarf berechnet wird
- **THEN** sind die Quellen „Mifflin 1990“, „NASEM 2023“, „Herrmann 2024“, „Iraki 2019“ und „Helms 2023“
