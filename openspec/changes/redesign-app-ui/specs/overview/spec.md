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
