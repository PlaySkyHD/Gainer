## RENAMED Requirements

- FROM: `### Requirement: Farbige Makros`
- TO: `### Requirement: Makros in fester Reihenfolge`

## MODIFIED Requirements

### Requirement: Übersicht mit dem Tag zuerst

Der erste Tab SHALL „Übersicht“ heißen und beim App-Start mit dem heutigen Tag ausgewählt sein. Die Seite SHALL zuerst die Panels des gewählten Tages zeigen: heute Training, Ernährung, Gewicht, die Kacheln des Check-ins und die Trainingsübersicht, an anderen Tagen Plan oder Training, Ernährung und Check-in. Zeigt die Karte für heute keine Signaltaste (Ruhetag, erledigt), SHALL die Ernährung an erster Stelle stehen. Der Monatskalender SHALL als letztes Panel darunter stehen.

#### Scenario: App öffnen
- **GIVEN** heute ist Samstag, der 24. Oktober
- **WHEN** der Nutzer die App öffnet
- **THEN** ist der Tab „Übersicht“ aktiv, oben steht „Heute“ und die Ernährung von heute steht vor dem Monatskalender

#### Scenario: Tag im Kalender wählen
- **GIVEN** der Nutzer hat bis zum Monatskalender gescrollt
- **WHEN** er den 18. Oktober antippt
- **THEN** scrollt die Seite nach oben und zeigt die Werte des 18. Oktober

#### Scenario: Ruhetag zeigt die Ernährung zuerst
- **GIVEN** heute ist Ruhetag
- **WHEN** der Nutzer die Übersicht öffnet
- **THEN** steht das Panel „ERNÄHRUNG“ oben und darunter das Training als kompakte Zeile „Ruhetag“ ohne Taste

### Requirement: Tageswechsel oben

Oben links SHALL der Tagesnavigator stehen; er ist die einzige Datumsanzeige im Inhalt. VoiceOver MUST dazu das volle Datum vorlesen („Heute, Dienstag, 1. Dezember“). Die Pfeile SHALL einen Tag zurück oder vor wechseln, auch über Monatsgrenzen; ein Tipp auf den Text SHALL zum Monatskalender scrollen. Ist ein anderer Tag oder Monat zu sehen, SHALL die Kopftaste „Heute“ im Monatskalender zu heute führen. Rechts SHALL die Werkzeugtaste „Trainingsrhythmus“ stehen.

#### Scenario: Ein Tag zurück
- **GIVEN** die Übersicht zeigt den 1. November
- **WHEN** der Nutzer den linken Pfeil antippt
- **THEN** zeigt sie den 31. Oktober, und der Kalender unten zeigt Oktober

#### Scenario: Zurück zu heute
- **GIVEN** die Übersicht zeigt den 18. Oktober
- **WHEN** der Nutzer im Monatskalender „Heute“ antippt
- **THEN** zeigt sie den heutigen Tag oben, und die Taste verschwindet

### Requirement: Tagesmarkierungen

Jeder Tag im Raster SHALL höchstens diese Markierungen in fester Reihenfolge zeigen: Krafttraining beendet, Cardio beendet, Check-in vorhanden, geplantes Training (nur heute oder künftig und noch nicht erledigt), verpasstes Training. Sie MUST sich durch ihre Form unterscheiden (Kreis, Raute, Quadrat, Ring, Kreuz); Farbe trägt nur „verpasst“ (Warnfarbe). Ernährung MUST NOT eine Markierung erzeugen. Eine Legende SHALL die Markierungen des angezeigten Monats erklären.

#### Scenario: Markierungen
- **GIVEN** gestern wurde Push beendet und ein Check-in erfasst, morgen ist Pull geplant
- **WHEN** der Nutzer den Monat ansieht
- **THEN** zeigt gestern die Markierungen Krafttraining und Check-in und morgen die Markierung für geplant
- **AND** die Legende nennt „Kraft“, „Check-in“ und „Geplant“, aber nicht „Cardio“

#### Scenario: Markierungen ohne Farbe unterscheidbar
- **GIVEN** am 14. wurden Krafttraining und Cardio beendet
- **WHEN** der Nutzer den Monat ansieht
- **THEN** zeigt der 14. einen Kreis und eine Raute in Textfarbe, die Form allein unterscheidet sie

### Requirement: Plan-Karte

Die Plan-Karte SHALL das geplante Training mit Status zeigen (geplant, erledigt, verpasst, verschoben, übersprungen, pausiert, Ruhetag, „Stattdessen: …“) und die zulässigen Tagesaktionen aus `training-schedule` anbieten. Für heute zeigt sie das Panel „HEUTE · TRAINING“ aus `training-schedule`. „Training starten“ MUST nur am heutigen Tag erscheinen. Ohne Rhythmus MUST die Karte von heute auf „Rhythmus einrichten“ verweisen.

#### Scenario: Künftiger Tag
- **GIVEN** am Freitag ist Beine geplant
- **WHEN** der Nutzer Freitag antippt
- **THEN** zeigt nur die Plan-Karte „Beine“ mit „Verschieben…“ und „Überspringen“, aber ohne „Training starten“

### Requirement: Einträge des Tages

Die Karte Training SHALL beendete Krafttrainings mit Titel, Dauer und Volumen sowie Cardio-Einheiten zeigen; ein Tipp öffnet die Zusammenfassung bzw. Detailansicht. Die Karte Check-in SHALL Gewicht, Schritte, Schlaf, Ruhepuls und HRV des Tages zeigen, soweit vorhanden; ein Tipp öffnet den Tab „Check-in“. Heute stehen die Werte ohne Gewicht als Kacheln im 2er-Raster mit Kennung und Anzeige; „aus Apple Health“ steht nur bei live gelesenen Schritten.

#### Scenario: Vergangener Tag
- **GIVEN** am 14. wurde Pull beendet
- **WHEN** der Nutzer den 14. wählt
- **THEN** zeigt die Plan-Karte Pull als erledigt und die Karte Training das Training mit Dauer und Volumen

#### Scenario: Kacheln von heute
- **GIVEN** der heutige Check-in hat 7 h 18 min Schlaf und Apple Health meldet 8.460 Schritte
- **WHEN** der Nutzer die Übersicht öffnet
- **THEN** stehen die Kacheln „SCHRITTE 8.460“ mit „aus Apple Health“ und „SCHLAF 7 h 18 min“ nebeneinander

### Requirement: Ernährungskarte

Die Ernährungskarte SHALL die Kalorien des Tages aus den lokalen Ernährungsdaten als Panel „ERNÄHRUNG“ zeigen: oben die übrigen oder überschrittenen Kalorien als Leitzahl, daneben gegessen und Ziel, darunter eine Skala mit Zeiger zum Ziel und die Makros. Ohne Ziel steht nur die gegessene Menge, ohne Skala. Ballaststoffe, Salz und die Einzelwerte stehen im Tab „Essen“. Die Karte MUST keinen Durchschnitt über mehrere Tage zeigen. Ein Tipp öffnet den Tab „Essen“ für diesen Tag.

#### Scenario: Teil des Ziels gegessen
- **GIVEN** am 14. wurden 2.350 kcal bei einem Ziel von 2.600 kcal erfasst
- **WHEN** der Nutzer den 14. wählt
- **THEN** zeigt die Karte die Leitzahl 250 kcal übrig, daneben 2.350 kcal gegessen und 2.600 kcal Ziel

#### Scenario: Zurück aus dem Ernährungs-Tab
- **GIVEN** die Karte zeigt für heute 100 kcal gegessen
- **WHEN** der Nutzer im Tab „Essen“ Essen hinzufügt und zur Übersicht zurückkehrt
- **THEN** zeigt die Karte die neue Summe, ohne dass eine Verbindung nötig ist

### Requirement: Makros in fester Reihenfolge

Protein, Kohlenhydrate und Fett SHALL auf der Ernährungskarte der Übersicht und der Tageskarte im Tab „Essen“ in dieser Reihenfolge und gleicher Form stehen: Name, Wert und Skala, einfarbig in Textfarben, ohne Farbpunkt. Über dem Ziel SHALL die Skala voll in Warnfarbe mit Kerbe stehen, dazu Warnsymbol und Text. Ist ein Makro vollständig erfasst und gibt es ein Ziel, SHALL darunter der Rest stehen („noch 60 g“, „12 g über Ziel“, „Ziel erreicht“). Ab Textgröße 1,15 stehen die Makros als Zeilen.

#### Scenario: Makros unterscheiden
- **GIVEN** ein Tag mit 66 g Protein, 51 g Kohlenhydraten und 29 g Fett
- **WHEN** der Nutzer die Ernährungskarte ansieht
- **THEN** stehen Protein, Kohlenhydrate und Fett in dieser Reihenfolge mit Name, Wert und Skala in Textfarben, ohne Farbcodierung

#### Scenario: Über dem Ziel
- **GIVEN** Fett 95 g bei einem Ziel von 80 g
- **WHEN** die Karte angezeigt wird
- **THEN** ist die Fett-Skala voll in Warnfarbe mit Kerbe, und darunter steht „15 g über Ziel“ mit Warnsymbol

### Requirement: Gewichtskarte zeigt das Alter des Eintrags

Die Gewichtskarte SHALL das letzte Gewicht als Leitzahl und darunter sein Alter in Kalendertagen zum lokalen heutigen Datum zeigen: „Heute“ und „Gestern“ in Sekundärfarbe, 2 bis 6 Tage „vor N Tagen“ in Warnfarbe mit Warnsymbol, ab 7 Tagen in Fehlerfarbe mit Fehlersymbol. Das Label MUST für Screenreader als „Letztes Gewicht: …“ erreichbar sein. Ist das letzte Gewicht nicht von heute, SHALL die Taste „Check-in eintragen“ den Check-in öffnen.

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
- **THEN** steht „vor 2 Tagen“ (bzw. „vor 6 Tagen“) mit Warnsymbol in Warnfarbe darunter

#### Scenario: Gewicht von vor 7 Tagen oder älter
- **GIVEN** der letzte Eintrag ist 7 Tage alt
- **WHEN** die Karte erscheint
- **THEN** steht „vor 7 Tagen“ mit Fehlersymbol in Fehlerfarbe darunter

#### Scenario: Einladung zum Check-in
- **GIVEN** der letzte Eintrag ist von gestern und heute ist ein Training offen
- **WHEN** die Karte erscheint
- **THEN** steht unter „Gestern“ die tonale Taste „Check-in eintragen“

## ADDED Requirements

### Requirement: Datum als Kennung über dem Titel

Über dem Titel „Übersicht“ SHALL der gewählte Tag als Kennung mit kurzem Wochentag und Datum stehen („DI · 1. DEZEMBER“), außerhalb des laufenden Jahres mit kurzem Monat und Jahr („MO · 29. SEPT. 2025“). VoiceOver MUST sie in normaler Schreibung lesen. Die Kennung ersetzt keine Datumsanzeige im Inhalt.

#### Scenario: Datum über dem Titel
- **GIVEN** heute ist Dienstag, der 1. Dezember
- **WHEN** der Nutzer die Übersicht öffnet
- **THEN** steht über „Übersicht“ die Kennung „DI · 1. DEZEMBER“, und der Tagesnavigator zeigt „Heute“

### Requirement: Rückkehr zu heute nach längerer Pause

War die App mindestens 30 Minuten im Hintergrund, SHALL die Übersicht bei der Rückkehr wieder heute zeigen und nach oben springen, außer ein Sheet oder Vollbild liegt über ihr. Eine nur inaktive App (Face ID, Mitteilungen) bleibt, wie sie ist.

#### Scenario: Rückkehr nach längerer Pause
- **GIVEN** der Nutzer hat abends den Vortag angesehen und die App in den Hintergrund geschickt
- **WHEN** er sie am nächsten Morgen wieder öffnet
- **THEN** zeigt die Übersicht heute oben mit der Karte des heutigen Trainings

### Requirement: Eine Signaltaste in der Übersicht

Die Übersicht SHALL höchstens eine Signaltaste zeigen. Ist heute ein Training offen oder läuft eines, ist „Training starten“ bzw. „Fortsetzen“ die Signaltaste, und „Check-in eintragen“ bleibt tonal. Sonst MUST „Check-in eintragen“ die Signaltaste sein. Neben der Taste trägt nur die Füllung der Kalorienskala Signal.

#### Scenario: Offenes Training ohne Check-in
- **GIVEN** heute ist Push offen und das letzte Gewicht ist von gestern
- **WHEN** der Nutzer die Übersicht öffnet
- **THEN** ist „Training starten“ die einzige Signaltaste, und „Check-in eintragen“ ist tonal

#### Scenario: Ruhetag ohne Check-in
- **GIVEN** heute ist Ruhetag und das letzte Gewicht ist von gestern
- **WHEN** der Nutzer die Übersicht öffnet
- **THEN** ist „Check-in eintragen“ die einzige Signaltaste

#### Scenario: Ruhetag mit Check-in
- **GIVEN** heute ist Ruhetag und der Check-in von heute ist erfasst
- **WHEN** der Nutzer die Übersicht öffnet
- **THEN** gibt es keine Signaltaste, nur die Füllung der Kalorienskala trägt Signal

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

### Requirement: Nebenwerte der Tageskarte

Ballaststoffe und Salz SHALL auf der Tageskarte im Tab „Essen“ als Nebenzeile in Text unter den Makros stehen; fehlende Werte heißen „nicht erfasst“. Die Ernährungskarte der Übersicht zeigt sie nicht.

#### Scenario: Salz nicht erfasst
- **GIVEN** ein Tag mit 29 g Ballaststoffen, aber ohne Salzangabe
- **WHEN** der Nutzer die Tageskarte im Tab „Essen“ ansieht
- **THEN** steht unter den Makros die Nebenzeile mit „Salz nicht erfasst“

### Requirement: Verlauf als Linie in Textfarbe

Der Gewichtsverlauf SHALL als Linie in Textfarbe mit 2 pt stehen; der letzte Messpunkt ist ein 6 × 6-Quadrat, die Ziellinie ist gestrichelt in der Steuerfarbe. Der Trend steht als Chip mit Richtungspfeil im Kopf der Gewichtskarte („↓ −0,4 kg/Woche“).

#### Scenario: Verlauf und Trend
- **GIVEN** drei Messungen fallen von 83,1 auf 82,4 kg, der Trend ist −0,4 kg pro Woche
- **WHEN** die Gewichtskarte erscheint
- **THEN** steht die Linie in Textfarbe mit einem Quadrat am letzten Punkt, und im Kopf steht der Chip „↓ −0,4 kg/Woche“
