## MODIFIED Requirements

### Requirement: Tageswechsel oben

Oben links SHALL die Tages-Pille stehen; sie ist die einzige Datumsanzeige der Seite, eine Datumsüberschrift über den Karten entfällt. VoiceOver MUST zur Pille das volle Datum vorlesen („Heute, Dienstag, 1. Dezember“). Die Pfeile SHALL einen Tag zurück oder vor wechseln, auch über Monatsgrenzen. Ein Tipp auf den Text SHALL zum Monatskalender scrollen. Ist ein anderer Tag als heute gewählt oder zeigt der Kalender einen anderen Monat, SHALL „Heute“ im Kopf des Monatskalenders zurück zum heutigen Tag führen. Der Rhythmus-Knopf trägt ein Listen-Symbol und heißt für VoiceOver „Trainingsrhythmus“. War die App mindestens 30 Minuten im Hintergrund, SHALL die Übersicht bei der Rückkehr wieder heute zeigen und nach oben springen, außer ein Sheet oder Vollbild liegt über ihr; eine nur inaktive App (Face ID, Mitteilungen) bleibt, wie sie ist.

#### Scenario: Ein Tag zurück
- **GIVEN** die Übersicht zeigt den 1. November
- **WHEN** der Nutzer den linken Pfeil antippt
- **THEN** zeigt sie den 31. Oktober, und der Kalender unten zeigt Oktober

#### Scenario: Zurück zu heute
- **GIVEN** die Übersicht zeigt den 18. Oktober
- **WHEN** der Nutzer im Monatskalender „Heute“ antippt
- **THEN** zeigt sie den heutigen Tag oben, und der Button verschwindet

#### Scenario: Rückkehr nach längerer Pause
- **GIVEN** der Nutzer hat abends den Vortag angesehen und die App in den Hintergrund geschickt
- **WHEN** er sie am nächsten Morgen wieder öffnet
- **THEN** zeigt die Übersicht heute oben mit der Karte des heutigen Trainings

### Requirement: Tagesmarkierungen

Jeder Tag im Raster SHALL höchstens diese Markierungen in fester Reihenfolge zeigen: Krafttraining beendet, Cardio beendet, Check-in vorhanden, geplantes Training (nur heute oder künftig und noch nicht erledigt), verpasstes Training. Ernährung MUST NOT eine Markierung erzeugen. Unter dem Raster SHALL eine Legende die Markierungen erklären, die im angezeigten Monat vorkommen.

#### Scenario: Markierungen
- **GIVEN** gestern wurde Push beendet und ein Check-in erfasst, morgen ist Pull geplant
- **WHEN** der Nutzer den Monat ansieht
- **THEN** zeigt gestern die Markierungen Krafttraining und Check-in und morgen die Markierung für geplant
- **AND** die Legende nennt „Kraft“, „Check-in“ und „Geplant“, aber nicht „Cardio“

### Requirement: Ernährungskarte

Die Ernährungskarte SHALL die Kalorien des Tages aus den lokalen Ernährungsdaten für den schnellen Blick zeigen: links einen offenen Ring mit den übrigen oder überschrittenen Kalorien und darunter „gegessen / Ziel kcal“, rechts daneben Protein, Kohlenhydrate und Fett in dieser Reihenfolge, jeweils mit dem Rest („noch 60 g“) oder ohne Ziel dem Wert und einem Balken. Ballaststoffe, Salz und die Einzelwerte stehen im Tab „Essen“. Bei großer Schrift ersetzt die Zahl der übrigen Kalorien den Ring, und die Makros stehen darunter. Ohne Ziel gibt es keinen Ring, nur die gegessene Menge. Die Karte MUST keinen Durchschnitt über mehrere Tage zeigen. Ein Tipp öffnet den Tab „Essen“ für diesen Tag.

#### Scenario: Teil des Ziels gegessen
- **GIVEN** am 14. wurden 2.350 kcal bei einem Ziel von 2.600 kcal erfasst
- **WHEN** der Nutzer den 14. wählt
- **THEN** zeigt die Karte im Ring 250 kcal übrig und darunter „2.350 / 2.600 kcal“

#### Scenario: Zurück aus dem Ernährungs-Tab
- **GIVEN** die Karte zeigt für heute 100 kcal gegessen
- **WHEN** der Nutzer im Tab „Essen“ Essen hinzufügt und zur Übersicht zurückkehrt
- **THEN** zeigt die Karte die neue Summe, ohne dass eine Verbindung nötig ist

### Requirement: Farbige Makros

Protein, Kohlenhydrate und Fett SHALL auf der Ernährungskarte der Übersicht und auf der Tageskarte im Tab „Essen“ in dieser Reihenfolge und in derselben Darstellung stehen (Name mit Farbpunkt, Wert, Balken) und je eine eigene Farbe für Punkt und Balken haben. Werte und Namen MUST in Textfarben stehen. Über dem Ziel SHALL der Balken die Warnfarbe zeigen. Ist ein Makro für den Tag vollständig erfasst und gibt es ein Ziel, SHALL darunter der Rest stehen („noch 60 g“, „12 g über Ziel“, „Ziel erreicht“), aus denselben ganzen Gramm wie der Wert. Ballaststoffe und Salz SHALL als Nebenzeile in Text darunter stehen; fehlende Werte heißen „nicht erfasst“. Passen drei Spalten bei großer Schrift nicht, stehen die Makros untereinander.

#### Scenario: Makros unterscheiden
- **GIVEN** ein Tag mit 66 g Protein, 51 g Kohlenhydraten und 29 g Fett
- **WHEN** der Nutzer die Ernährungskarte ansieht
- **THEN** hat jede Makrospalte einen farbigen Punkt und Balken in ihrer Farbe, und die Werte stehen in Textfarbe

#### Scenario: Über dem Ziel
- **GIVEN** Fett 95 g bei einem Ziel von 80 g
- **WHEN** die Karte angezeigt wird
- **THEN** ist der Fett-Balken voll und in Warnfarbe

### Requirement: Gewichtskarte zeigt das Alter des Eintrags

Die Gewichtskarte SHALL unter dem letzten Gewicht das Alter des Eintrags in Kalendertagen gegenüber dem lokalen heutigen Datum zeigen. 0 Tage: „Heute“; 1 Tag: „Gestern“ (beide in Sekundärfarbe); 2 bis 6 Tage: „vor N Tagen“ in Warnfarbe; ab 7 Tagen: „vor N Tagen“ in Fehlerfarbe. Das Label MUST für Screenreader als „Letztes Gewicht: …“ erreichbar sein. Ist das letzte Gewicht nicht von heute, SHALL die Karte darunter „Check-in eintragen“ in Akzentfarbe zeigen; ein Tipp öffnet den Check-in.

#### Scenario: Gewicht von heute
- **GIVEN** der letzte Eintrag ist von heute
- **WHEN** die Karte erscheint
- **THEN** steht „Heute“ in Sekundärfarbe darunter

#### Scenario: Gewicht von gestern
- **GIVEN** der letzte Eintrag ist von gestern
- **WHEN** die Karte erscheint
- **THEN** steht „Gestern“ in Sekundärfarbe darunter

#### Scenario: Gewicht von vor 2 bis 6 Tagen
- **GIVEN** der letzte Eintrag ist 2 Tage alt (oder 6 Tage alt)
- **WHEN** die Karte erscheint
- **THEN** steht „vor 2 Tagen“ (bzw. „vor 6 Tagen“) in Warnfarbe darunter

#### Scenario: Gewicht von vor 7 Tagen oder älter
- **GIVEN** der letzte Eintrag ist 7 Tage alt
- **WHEN** die Karte erscheint
- **THEN** steht „vor 7 Tagen“ in Fehlerfarbe darunter

#### Scenario: Einladung zum Check-in
- **GIVEN** der letzte Eintrag ist von gestern
- **WHEN** die Karte erscheint
- **THEN** steht unter „Gestern“ die Zeile „Check-in eintragen“

## ADDED Requirements

### Requirement: Ziel und Zeitraum im Gewichtsverlauf

Der Gewichtsverlauf in Übersicht und Check-in SHALL unter der Grafik den Zeitraum vom ersten bis zum letzten Messtag nennen. Liegt das Zielgewicht im Wertebereich der Messungen oder höchstens die halbe Spanne (mindestens 1 kg) davon entfernt, SHALL die Skala es einschließen und eine gestrichelte Ziellinie mit „Ziel 82 kg“ zeigen; sonst zeigt „Ziel … ↓“ bzw. „↑“ darunter die Richtung. Im Check-in-Tab gilt das lokal gesicherte Ziel. VoiceOver MUST das Ziel mitnennen. Es gibt keine Prognose.

#### Scenario: Ziel außerhalb des Bereichs
- **GIVEN** Messungen zwischen 82,4 und 84,6 kg und ein Ziel von 78 kg
- **WHEN** die Gewichtskarte erscheint
- **THEN** steht unter der Grafik der Zeitraum und „Ziel 78 kg ↓“, und es gibt keine Ziellinie in der Grafik

#### Scenario: Ziel im Bereich
- **GIVEN** Messungen zwischen 81 und 84 kg und ein Ziel von 82 kg
- **WHEN** die Gewichtskarte erscheint
- **THEN** zeigt die Grafik eine gestrichelte Linie bei 82 kg

#### Scenario: Ziel knapp unter den Messungen
- **GIVEN** Messungen zwischen 81,5 und 82 kg (halbe Spanne 0,25 kg, also gilt 1 kg) und ein Ziel von 81 kg
- **WHEN** die Gewichtskarte erscheint
- **THEN** reicht die Skala bis 81 kg, am unteren Rand steht eine gestrichelte Linie mit „Ziel 81 kg“, und es gibt keinen Pfeil

#### Scenario: Ziel knapp zu weit entfernt
- **GIVEN** Messungen zwischen 81,5 und 82 kg und ein Ziel von 80,4 kg, 1,1 kg unter dem tiefsten Wert
- **WHEN** die Gewichtskarte erscheint
- **THEN** steht unter der Grafik „Ziel 80,4 kg ↓“, und es gibt keine Ziellinie

#### Scenario: Halbe Spanne über 1 kg
- **GIVEN** Messungen zwischen 82,4 und 84,9 kg (halbe Spanne 1,25 kg) und ein Ziel von 82 kg
- **WHEN** die Gewichtskarte erscheint
- **THEN** zeigt die Grafik die gestrichelte Ziellinie mit „Ziel 82 kg“

#### Scenario: Ziel weit unter einer breiten Spanne
- **GIVEN** Messungen zwischen 82,4 und 84,9 kg und ein Ziel von 78 kg
- **WHEN** die Gewichtskarte erscheint
- **THEN** steht unter der Grafik „Ziel 78 kg ↓“, und es gibt keine Ziellinie

#### Scenario: Neues Ziel im Check-in-Tab
- **GIVEN** der Nutzer hat gerade ein Ziel von 80 kg lokal gesichert, und die Übersicht kennt es noch nicht
- **WHEN** er im Check-in-Tab den Gewichtsverlauf ansieht
- **THEN** richtet sich Ziellinie bzw. Richtungshinweis nach 80 kg
