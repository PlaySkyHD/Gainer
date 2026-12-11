## ADDED Requirements

### Requirement: Makroziele nur mit Körpergewicht

Zeigt eine Seite kein Körpergewicht, MUST ihre Momentaufnahme bei Tag, Woche und Monat für jeden Tag, dessen Ziel nicht von Hand gesetzt ist, nur das kcal-Ziel enthalten, weil Eiweiß-, Kohlenhydrat- und Fettziel eines berechneten Ziels vom Körpergewicht abhängen. Ist die Herkunft unbekannt, gilt das Ziel als berechnet. Ein von Hand gesetztes Ziel SHALL seine Makroziele behalten. Gegessene Kalorien und Makros SHALL bleiben.

#### Scenario: Berechnetes Ziel im Gewichtszweig des Fettziels
- **GIVEN** ein Tag mit einem berechneten Ziel von 2.000 kcal mit 180 g Eiweiß, 158 g Kohlenhydraten und 72 g Fett, also 0,8 g Fett je kg bei 90 kg und mehr als 0,25 · 2.000 kcal / 9 kcal je g ≈ 56 g
- **WHEN** Nutzer A einen Link ohne Körpergewicht erstellt
- **THEN** enthält die Momentaufnahme das kcal-Ziel 2.000, aber kein Eiweiß-, Kohlenhydrat- oder Fettziel, und das Tagesziel der Seite lautet „2.000 kcal“ ohne Makros

#### Scenario: Berechnetes Ziel mit Körpergewicht
- **GIVEN** derselbe Tag
- **WHEN** Nutzer A einen Link mit Körpergewicht erstellt
- **THEN** lautet das Tagesziel der Seite „2.000 kcal · Eiweiß 180 g · Kohlenhydrate 158 g · Fett 72 g“

#### Scenario: Von Hand gesetztes Ziel
- **GIVEN** ein Tag mit einem von Hand gesetzten Ziel von 2.500 kcal mit 160 g Eiweiß
- **WHEN** Nutzer A einen Link ohne Körpergewicht erstellt
- **THEN** enthält die Momentaufnahme das Eiweißziel 160 g, und die Kennzahl Eiweiß nennt „Ziel mindestens 160 g“

### Requirement: Makroziele im Zeitraum

Bei Woche und Monat SHALL jeder Tag seinem eigenen Ziel folgen. Hat ein erfasster Tag ein ausgeblendetes Makroziel, MUST das mittlere Ziel nur kcal enthalten, und „Kurz erklärt“ MUST kein Eiweiß- oder Fettziel nennen. „Eiweiß erreicht“ (Überschrift, Tag für Tag, Tage unter 90 % in „Kurz erklärt“) MUST nur Tage mit sichtbarem Eiweißziel zählen. „Makros je Tag“ MUST den Strich am Ziel nur an Tagen mit sichtbarem Makroziel zeigen.

#### Scenario: Woche mit gemischten Zielen
- **GIVEN** eine Woche mit zwei erfassten Tagen: Montag mit einem von Hand gesetzten Ziel von 2.500 kcal mit 160 g Eiweiß, Dienstag mit einem berechneten Ziel von 2.000 kcal mit 180 g Eiweiß
- **WHEN** Nutzer A die Woche ohne Körpergewicht teilt
- **THEN** enthält der Montag sein Eiweißziel, der Dienstag nur 2.000 kcal, das mittlere Ziel nur 2.250 kcal, „Kurz erklärt“ nennt kein Eiweißziel, und „Makros je Tag“ zeigt den Strich nur am Montag

#### Scenario: Monat mit berechnetem Ziel
- **GIVEN** ein Monat, dessen erfasste Tage ein berechnetes Ziel von 2.000 kcal mit 180 g Eiweiß haben
- **WHEN** Nutzer A den Monat ohne Körpergewicht teilt
- **THEN** nennt „Ernährung im Schnitt“ das mittlere Ziel 2.000 kcal und kein Eiweißziel

### Requirement: Hinweis auf ausgeblendete Makroziele

Fehlen auf einer Seite Makroziele wegen des Körpergewichts, MUST der Fuß „Makroziele“ unter „Ausgeblendet“ nennen, nach „Körpergewicht“ und gegebenenfalls „geschätzte Energie“. Fehlen keine, MUST der Eintrag fehlen. Die Karte „Makros“ eines Tages mit Einträgen SHALL dann „Makroziele ausgeblendet, weil das Körpergewicht ausgeblendet ist.“ zeigen.

#### Scenario: Fuß eines Tages mit berechnetem Ziel
- **GIVEN** ein Tag mit einem berechneten Ziel
- **WHEN** Nutzer A ihn ohne Körpergewicht und ohne Notizen teilt und die Seite aufgerufen wird
- **THEN** nennt der Fuß „Ausgeblendet: Notizen, Körpergewicht, Makroziele“, und die Karte „Makros“ zeigt „Makroziele ausgeblendet, weil das Körpergewicht ausgeblendet ist.“

#### Scenario: Fuß eines Tages mit von Hand gesetztem Ziel
- **GIVEN** ein Tag mit einem von Hand gesetzten Ziel
- **WHEN** Nutzer A ihn ohne Körpergewicht teilt
- **THEN** nennt der Fuß „Makroziele“ nicht
