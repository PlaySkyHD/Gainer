## MODIFIED Requirements

### Requirement: Energie im geteilten Training

Die Kennzahlen eines geteilten Trainings, auch im Trainingsteil eines Tages, SHALL die Kachel „Energie“ mit dem gespeicherten Wert aus #820 und seiner Herkunft wie in der App zeigen; eine Schätzung MUST „≈“ vor dem Wert tragen. Ohne Energie MUST die Kachel fehlen. Eine Schätzung erscheint nur mit eingeschaltetem Körpergewicht (Anforderung „Geschätzte Energie nur mit Körpergewicht“).

#### Scenario: Geschätzte Energie
- **GIVEN** ein Training mit 295 kcal, Methode `met`, und eingeschaltetem Körpergewicht
- **WHEN** die Seite gerendert wird
- **THEN** zeigt die Kachel „≈ 295 kcal“ mit „Energie, aus Dauer und Gewicht geschätzt“

#### Scenario: Gemessene Energie
- **GIVEN** ein Training mit 412 kcal, Methode `watch`, und ausgeblendetem Körpergewicht
- **WHEN** die Seite gerendert wird
- **THEN** zeigt die Kachel „412 kcal“ mit „Energie, Apple Watch“

#### Scenario: Ohne Energie
- **GIVEN** ein Training ohne Energie
- **WHEN** die Seite gerendert wird
- **THEN** fehlt die Kachel „Energie“

### Requirement: Ansicht Cardio

Die Seite einer Cardio-Einheit SHALL Sportart, Datum und Uhrzeit, Distanz (mit Strecke „· GPS“), aktive Zeit, Tempo Ø (auf dem Rad km/h), Anstieg und gemessene oder eingetragene Energie mit Herkunft zeigen. Mit Strecke folgen die Streckenlinie als SVG ohne Kartenhintergrund, nach Tempo gefärbt wie in der App mit Legende „Farbe der Linie: langsamer bis schneller“, die Splits mit hervorgehobenem schnellsten Kilometer, das Höhenprofil (höchstens 300 Punkte) und die Bestzeiten mit „Neue Bestzeit“.

#### Scenario: Lauf mit Bestzeit
- **GIVEN** ein Lauf über 10 km mit Strecke, Höhe und einer neuen Bestzeit über 5 km
- **WHEN** die Seite abgerufen wird
- **THEN** lautet die Überschrift „Laufen über 10 km mit neuer Bestzeit über 5 km“, und die Seite zeigt Streckenlinie, 10 Splits, Höhenprofil mit Anstieg und Abstieg und „Neue Bestzeit“ bei 5 km
- **AND** sie enthält weder die Id der Einheit noch Koordinaten

#### Scenario: Radfahrt
- **GIVEN** eine Fahrt „Rad draußen“ über 42,0 km in 1:30:00 aktiver Zeit
- **WHEN** die Seite abgerufen wird
- **THEN** steht das Tempo als „28 km/h“ und die Splits zeigen km/h statt min/km

#### Scenario: Einheit nur mit Distanz
- **GIVEN** eine Einheit auf dem Rad-Ergometer mit 20 km Distanz, ohne Strecke und mit Energie von der Apple Watch
- **WHEN** die Seite abgerufen wird
- **THEN** zeigt sie Kopf, Energie und, mit Puls, die Pulskarte, aber weder Streckenlinie noch Splits noch Höhenprofil

## ADDED Requirements

### Requirement: Geschätzte Energie nur mit Körpergewicht

Zeigt eine Seite kein Körpergewicht (Schalter aus, bei Cardio immer), MUST ihre Momentaufnahme bei Training, Tag, Woche und Cardio keine geschätzte Energie (Methoden `power`, `heartRate`, `speed`, `met`) enthalten, weil sie linear vom Körpergewicht abhängt. Gemessene und eingetragene Energie (`watch`, `imported`, `manual`) SHALL bleiben. Eine Energiesumme, die eine ausgeblendete Schätzung enthielte, MUST ganz fehlen. In „Einheiten“ steht dann „ausgeblendet“.

#### Scenario: Krafttraining mit Schätzung ohne Körpergewicht
- **GIVEN** ein Krafttraining mit 295 kcal, Methode `met`
- **WHEN** Nutzer A einen Link ohne Körpergewicht erstellt
- **THEN** enthält die Momentaufnahme weder 295 kcal noch die Methode, und die Kachel „Energie“ fehlt

#### Scenario: Krafttraining mit Schätzung und Körpergewicht
- **GIVEN** dasselbe Training
- **WHEN** Nutzer A einen Link mit Körpergewicht erstellt
- **THEN** zeigt die Kachel „≈ 295 kcal“ mit „Energie, aus Dauer und Gewicht geschätzt“

#### Scenario: Cardio mit Schätzung
- **GIVEN** ein Lauf mit 410 kcal, Methode `speed`, und ein zweiter Lauf mit 820 kcal, Methode `watch`
- **WHEN** Nutzer A beide teilt
- **THEN** enthält die Momentaufnahme des ersten keine Energie, und die Seite des zweiten zeigt „820 kcal“ mit „Energie, Apple Watch“

#### Scenario: Woche mit gemischten Methoden
- **GIVEN** eine Woche mit einem Lauf mit 420 kcal von der Apple Watch und einem Krafttraining mit 310 kcal, Methode `met`
- **WHEN** Nutzer A die Woche ohne Körpergewicht teilt
- **THEN** zeigt „Einheiten“ beim Lauf „420 kcal · Apple Watch“ und beim Krafttraining „ausgeblendet“, die Momentaufnahme enthält 310 kcal nicht, und die Seite zeigt keine Energiesumme

### Requirement: Hinweis auf ausgeblendete geschätzte Energie

Fehlt auf einer Seite geschätzte Energie wegen des Körpergewichts, MUST der Fuß „geschätzte Energie“ unter „Ausgeblendet“ nennen, direkt nach „Körpergewicht“, bei Cardio nach „Notizen“. Fehlt keine, MUST der Eintrag fehlen. Das Teilen-Sheet von Training und Tag SHALL unter dem Schalter „Körpergewicht“ „Ohne Körpergewicht fehlt auch geschätzte Energie.“ zeigen. Die feste Zeile im Sheet einer Cardio-Einheit MUST „Energie“ nur bei gemessener oder eingetragener Energie nennen.

#### Scenario: Fuß eines Trainings mit ausgeblendeter Schätzung
- **GIVEN** ein Krafttraining mit 295 kcal, Methode `met`
- **WHEN** Nutzer A es ohne Körpergewicht und ohne Notizen teilt und die Seite aufgerufen wird
- **THEN** nennt der Fuß „Ausgeblendet: Notizen, Körpergewicht, geschätzte Energie“

#### Scenario: Fuß ohne ausgeblendete Schätzung
- **GIVEN** ein Krafttraining mit 412 kcal von der Apple Watch
- **WHEN** Nutzer A es ohne Körpergewicht teilt
- **THEN** nennt der Fuß „geschätzte Energie“ nicht

#### Scenario: Hinweis im Teilen-Sheet
- **WHEN** der Nutzer das Teilen-Sheet eines beendeten Trainings öffnet
- **THEN** steht unter dem Schalter „Körpergewicht“ „Ohne Körpergewicht fehlt auch geschätzte Energie.“

#### Scenario: Cardio-Sheet mit geschätzter Energie
- **GIVEN** ein Lauf mit Strecke und 410 kcal, Methode `speed`
- **WHEN** der Nutzer das Teilen-Sheet öffnet
- **THEN** nennt die feste Zeile „Energie“ nicht
