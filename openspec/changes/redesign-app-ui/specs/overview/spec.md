## MODIFIED Requirements

### Requirement: Tageswechsel oben

Oben links SHALL die Tages-Pille stehen; sie ist die einzige Datumsanzeige der Seite, eine Datumsüberschrift über den Karten entfällt. VoiceOver MUST zur Pille das volle Datum vorlesen („Heute, Dienstag, 1. Dezember“). Die Pfeile SHALL einen Tag zurück oder vor wechseln, auch über Monatsgrenzen. Ein Tipp auf den Text SHALL zum Monatskalender scrollen. Ist ein anderer Tag als heute gewählt oder zeigt der Kalender einen anderen Monat, SHALL „Heute“ im Kopf des Monatskalenders zurück zum heutigen Tag führen. Der Rhythmus-Knopf trägt ein Listen-Symbol und heißt für VoiceOver „Trainingsrhythmus“.

#### Scenario: Ein Tag zurück
- **GIVEN** die Übersicht zeigt den 1. November
- **WHEN** der Nutzer den linken Pfeil antippt
- **THEN** zeigt sie den 31. Oktober, und der Kalender unten zeigt Oktober

#### Scenario: Zurück zu heute
- **GIVEN** die Übersicht zeigt den 18. Oktober
- **WHEN** der Nutzer im Monatskalender „Heute“ antippt
- **THEN** zeigt sie den heutigen Tag oben, und der Button verschwindet

### Requirement: Tagesmarkierungen

Jeder Tag im Raster SHALL höchstens diese Markierungen in fester Reihenfolge zeigen: Krafttraining beendet, Cardio beendet, Check-in vorhanden, geplantes Training (nur heute oder künftig und noch nicht erledigt), verpasstes Training. Ernährung MUST NOT eine Markierung erzeugen. Unter dem Raster SHALL eine Legende die Markierungen erklären, die im angezeigten Monat vorkommen.

#### Scenario: Markierungen
- **GIVEN** gestern wurde Push beendet und ein Check-in erfasst, morgen ist Pull geplant
- **WHEN** der Nutzer den Monat ansieht
- **THEN** zeigt gestern die Markierungen Krafttraining und Check-in und morgen die Markierung für geplant
- **AND** die Legende nennt „Kraft“, „Check-in“ und „Geplant“, aber nicht „Cardio“

### Requirement: Ernährungskarte

Die Ernährungskarte SHALL die Kalorien des Tages aus den lokalen Ernährungsdaten zeigen: links einen offenen Ring mit den übrigen oder überschrittenen Kalorien, rechts daneben „gegessen“ und „Ziel“. Darunter stehen Protein, Kohlenhydrate und Fett in dieser Reihenfolge mit ganzen Gramm und Balken, danach eine Nebenzeile für Ballaststoffe und Salz. Ohne Ziel steht nur „gegessen“ im Ring. Die Karte MUST keinen Durchschnitt über mehrere Tage zeigen. Ein Tipp öffnet den Tab „Essen“ für diesen Tag.

#### Scenario: Teil des Ziels gegessen
- **GIVEN** am 14. wurden 2.350 kcal bei einem Ziel von 2.600 kcal erfasst
- **WHEN** der Nutzer den 14. wählt
- **THEN** zeigt die Karte „gegessen“ 2.350 kcal, „Ziel“ 2.600 kcal und im Ring 250 kcal übrig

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

## ADDED Requirements

### Requirement: Ziel und Zeitraum im Gewichtsverlauf

Der Gewichtsverlauf in Übersicht und Check-in SHALL unter der Grafik den Zeitraum vom ersten bis zum letzten Messtag nennen. Liegt das Zielgewicht im gezeigten Wertebereich, SHALL eine gestrichelte Ziellinie erscheinen; sonst zeigt „Ziel … ↓“ bzw. „↑“ die Richtung. VoiceOver MUST das Ziel mitnennen.

#### Scenario: Ziel außerhalb des Bereichs
- **GIVEN** Messungen zwischen 82,4 und 84,6 kg und ein Ziel von 78 kg
- **WHEN** die Gewichtskarte erscheint
- **THEN** steht unter der Grafik der Zeitraum und „Ziel 78 kg ↓“, und es gibt keine Ziellinie in der Grafik

#### Scenario: Ziel im Bereich
- **GIVEN** Messungen zwischen 81 und 84 kg und ein Ziel von 82 kg
- **WHEN** die Gewichtskarte erscheint
- **THEN** zeigt die Grafik eine gestrichelte Linie bei 82 kg
