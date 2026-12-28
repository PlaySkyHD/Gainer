# overview Specification

## Purpose
Der erste Tab „Übersicht“ zeigt zuerst den gewählten Tag mit Plan, Training, Ernährung, Gewicht, Trainingsübersicht und Check-in und darunter den Monatskalender. Er arbeitet aus lokalen Daten und offline.

## Requirements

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

### Requirement: Monatskalender

Der Monatskalender SHALL mit Montag beginnen, deutsche Monats- und Wochentagsnamen nutzen, heute hervorheben und den gewählten Tag markieren. Wischen nach links oder rechts und die Pfeile „Vorheriger Monat“ und „Nächster Monat“ MUST den Monat wechseln. Danach ist heute gewählt, wenn heute im Monat liegt, sonst der Erste des Monats.

#### Scenario: Monat wechseln
- **GIVEN** heute ist der 24. Oktober und der Kalender zeigt Oktober
- **WHEN** der Nutzer nach links wischt
- **THEN** zeigt der Kalender November und der 1. November ist gewählt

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

### Requirement: Karten des Tages

Eine Karte MUST nur erscheinen, wenn es für den Tag Inhalt gibt. Gewicht und Trainingsübersicht erscheinen nur für heute. Hat ein vergangener Tag keinen Inhalt, zeigt die Ansicht „Keine Einträge“, ein künftiger Tag ohne Plan „Nichts geplant“. Zahlen MUST deutsch formatiert und beschriftet sein.

#### Scenario: Leerer Tag
- **GIVEN** am 3. wurde nichts erfasst und kein Rhythmus galt
- **WHEN** der Nutzer den 3. wählt
- **THEN** zeigt die Übersicht „Keine Einträge“

#### Scenario: Vergangener Tag ohne Gewichtskarte
- **GIVEN** am 14. gibt es einen Check-in mit 80,4 kg
- **WHEN** der Nutzer den 14. wählt
- **THEN** zeigt die Check-in-Karte 80,4 kg, und es gibt keine Gewichtskarte mit Verlauf und keine Trainingsübersicht

### Requirement: Plan-Karte

Die Plan-Karte SHALL das geplante Training mit Status zeigen (geplant, erledigt, verpasst, verschoben, übersprungen, Rhythmus verschoben, Ruhetag, „Stattdessen: …“) und die zulässigen Tagesaktionen aus `training-schedule` anbieten. Für heute zeigt sie das Panel „HEUTE · TRAINING“ aus `training-schedule`. „Training starten“ MUST nur am heutigen Tag erscheinen. Ohne Rhythmus MUST die Karte von heute auf „Rhythmus einrichten“ verweisen.

#### Scenario: Künftiger Tag
- **GIVEN** am Freitag ist Beine geplant
- **WHEN** der Nutzer Freitag antippt
- **THEN** zeigt nur die Plan-Karte „Beine“ mit „Verschieben…“ und „Überspringen“, aber ohne „Training starten“

### Requirement: Einträge des Tages

Die Karte Training SHALL beendete Krafttrainings mit Titel, Dauer und Volumen sowie Cardio-Einheiten zeigen; ein Tipp öffnet die Zusammenfassung bzw. Detailansicht. Die Karte Check-in SHALL Gewicht, Schritte, Schlaf, Ruhepuls und HRV des Tages zeigen, die letzten drei sonst aus Apple Health; ein Tipp öffnet „Check-in“. Heute stehen sie ohne Gewicht als Kacheln im 2er-Raster; „aus Apple Health“ steht nur bei von dort gelesenen Werten.

#### Scenario: Vergangener Tag
- **GIVEN** am 14. wurde Pull beendet
- **WHEN** der Nutzer den 14. wählt
- **THEN** zeigt die Plan-Karte Pull als erledigt und die Karte Training das Training mit Dauer und Volumen

#### Scenario: Kacheln von heute
- **GIVEN** der heutige Check-in hat 7 h 18 min Schlaf und Apple Health meldet 8.460 Schritte
- **WHEN** der Nutzer die Übersicht öffnet
- **THEN** stehen die Kacheln „SCHRITTE 8.460“ mit „aus Apple Health“ und „SCHLAF 7 h 18 min“ nebeneinander

#### Scenario: Erholungswerte ohne Check-in
- **GIVEN** es gibt keinen Check-in, aber Schlaf, Ruhepuls und HRV aus Apple Health
- **WHEN** der Nutzer den Tag in der Übersicht öffnet
- **THEN** stehen heute drei Kacheln mit „aus Apple Health“, die HRV als „HRV (SDNN)“, und an einem vergangenen Tag dieselben Werte in der Karte „Erholung“

### Requirement: Ernährungskarte

Die Ernährungskarte SHALL die Kalorien des Tages aus den lokalen Ernährungsdaten als Panel „ERNÄHRUNG“ zeigen: mit Ziel einen kompakten Kalorienbogen mit den übrigen oder überschrittenen Kalorien in der Mitte, daneben gegessen und Ziel, darunter die Makros; ab Textgröße 1,3 Leitzahl und Skala. Ohne Ziel steht nur die gegessene Menge. Ballaststoffe, Salz und Einzelwerte stehen im Tab „Essen“. Die Karte MUST keinen Durchschnitt über mehrere Tage zeigen. Ein Tipp öffnet „Essen“ für diesen Tag.

#### Scenario: Teil des Ziels gegessen
- **GIVEN** am 14. wurden 2.350 kcal bei einem Ziel von 2.600 kcal erfasst
- **WHEN** der Nutzer den 14. wählt
- **THEN** zeigt der Kalorienbogen in der Mitte 250 und „kcal übrig“, daneben 2.350 gegessen und 2.600 Ziel

#### Scenario: Protein-Rest im ersten Bildschirm
- **GIVEN** ein iPhone mit 393 × 852 pt, normale Textgröße, heute ein offenes Training und 105 von 165 g Protein
- **WHEN** die Übersicht erscheint
- **THEN** steht „noch 60 g“ unter dem Proteinbalken vollständig über der Tableiste und ihrem Auslauf, ohne zu scrollen

#### Scenario: Zurück aus dem Ernährungs-Tab
- **GIVEN** die Karte zeigt für heute 100 kcal gegessen
- **WHEN** der Nutzer im Tab „Essen“ Essen hinzufügt und zur Übersicht zurückkehrt
- **THEN** zeigt die Karte die neue Summe, ohne dass eine Verbindung nötig ist

#### Scenario: Große Schrift
- **GIVEN** die Textgröße ist 1,3 oder größer
- **WHEN** die Ernährungskarte mit Ziel erscheint
- **THEN** stehen statt des Bogens die Leitzahl mit „übrig“ und die Skala zum Ziel, und nichts läuft über

### Requirement: Farbige Makros in fester Reihenfolge

Protein, Kohlenhydrate und Fett SHALL auf der Ernährungskarte der Übersicht und der Tageskarte im Tab „Essen“ in dieser Reihenfolge und gleicher Form stehen: Farbmarke, Name, Wert und Balken in der Domänenfarbe, nie als Aktion oder Text. Über dem Ziel SHALL der Balken voll in Warnfarbe mit Kerbe stehen, dazu Warnsymbol und Text. Ist ein Makro vollständig erfasst und gibt es ein Ziel, SHALL darunter der Rest stehen („noch 60 g“, „12 g über Ziel“, „Ziel erreicht“). Ab Textgröße 1,15 als Zeilen.

#### Scenario: Makros unterscheiden
- **GIVEN** ein Tag mit 66 g Protein, 51 g Kohlenhydraten und 29 g Fett
- **WHEN** der Nutzer die Ernährungskarte ansieht
- **THEN** stehen Protein (blau), Kohlenhydrate (gelb) und Fett (pink) in dieser Reihenfolge mit Farbmarke, Name, Wert und Balken in ihrer Domänenfarbe, und die Farbe trägt nie allein Information

#### Scenario: Über dem Ziel
- **GIVEN** Fett 95 g bei einem Ziel von 80 g
- **WHEN** die Karte angezeigt wird
- **THEN** ist der Fett-Balken voll in Warnfarbe mit Kerbe, die Farbmarke bleibt pink, und darunter steht „15 g über Ziel“ mit Warnsymbol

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

### Requirement: Trainingsübersicht

Die Trainingsübersicht für heute SHALL die Zahl der Trainings der letzten 7 Tage und das Volumen der letzten 30 Tage aus der Dashboard-Auswertung zeigen. Ein Tipp öffnet den Trainings-Tab. Ohne Training steht „Noch kein Training diese Woche“.

#### Scenario: Trainingskarte
- **GIVEN** 4 Trainings in 7 Tagen
- **WHEN** der Nutzer die Übersicht für heute öffnet
- **THEN** zeigt die Karte „4 Trainings in 7 Tagen“ und das Volumen der letzten 30 Tage

### Requirement: Rhythmus aus der Übersicht

Die Toolbar der Übersicht SHALL einen Zugang zum Rhythmus-Editor bieten.

#### Scenario: Kein Rhythmus
- **GIVEN** der Nutzer hat keinen Rhythmus
- **WHEN** er die Übersicht öffnet
- **THEN** zeigt die Plan-Karte „Rhythmus einrichten“ und keine Tage haben die Markierung für geplant

### Requirement: Offline und Aktualität

Die Karten des Tages und der Monatskalender MUST aus lokalen Daten berechnet werden und offline funktionieren; Gewicht und Trainingsübersicht zeigen bei fehlender Verbindung die zuletzt gespeicherten Werte mit Hinweis. Nach einer Änderung in einem anderen Tab, etwa einem beendeten Training oder einer erfassten Mahlzeit, oder nach einem Sync MUST er beim nächsten Anzeigen den neuen Stand zeigen.

#### Scenario: Training beendet
- **GIVEN** heute ist Push geplant
- **WHEN** der Nutzer im Trainings-Tab ein Push-Training beendet und zur Übersicht wechselt
- **THEN** zeigt heute Push als erledigt und die Markierung für Krafttraining

### Requirement: Schritte von heute live

Die Übersicht SHALL für heute die Schrittzahl aus Apple Health zeigen und sie neu lesen, wenn die Übersicht sichtbar wird, die App zurückkommt oder der Nutzer herunterzieht. Der Live-Wert SHALL den gespeicherten Wert des heutigen Check-ins ersetzen. Gibt es heute keinen Check-in, SHALL die Check-in-Karte nur die Schritte zeigen. Das Lesen MUST NOT einen Berechtigungsdialog öffnen.

#### Scenario: Morgens eingecheckt, mittags geöffnet
- **GIVEN** der heutige Check-in hat um 7 Uhr 1.200 Schritte gespeichert und Apple Health meldet jetzt 8.450
- **WHEN** der Nutzer die Übersicht öffnet
- **THEN** zeigt die Check-in-Karte „Schritte 8.450“

#### Scenario: Noch kein Check-in heute
- **GIVEN** es gibt heute keinen Check-in und Apple Health meldet 3.100 Schritte
- **WHEN** die Übersicht lädt
- **THEN** zeigt die Check-in-Karte nur „Schritte 3.100“

#### Scenario: Kein Zugriff
- **GIVEN** Apple Health liefert keine Schritte
- **WHEN** die Übersicht lädt
- **THEN** bleibt der gespeicherte Wert stehen, und es erscheint kein Dialog

### Requirement: Vergangene Tage nachziehen

Beim selben Anlass SHALL die App für Check-ins der letzten 7 Tage ohne heute die Tagessumme aus Apple Health lesen. Ist sie größer als 0 und weicht sie vom gespeicherten Wert ab, SHALL sie nur die Schritte des Check-ins aktualisieren und synchronisieren; alle anderen Werte MUST unverändert bleiben. Tage ohne Check-in MUST NOT angelegt werden.

#### Scenario: Gestern nachgezogen
- **GIVEN** der Check-in von gestern hat 1.200 Schritte und Apple Health meldet für gestern 11.800
- **WHEN** die Übersicht heute lädt
- **THEN** speichert der Check-in von gestern 11.800 Schritte mit unverändertem Gewicht und Schlaf, und eine Sync-Änderung ist vorgemerkt

#### Scenario: Unverändert
- **GIVEN** der gespeicherte Wert entspricht Apple Health
- **WHEN** die Übersicht lädt
- **THEN** entsteht keine Sync-Änderung

### Requirement: Rückmeldung im Monatskalender

Kalendertage SHALL beim Drücken reagieren und die Auswahl mit Auswahl-Haptik bestätigen. Der Toolbar-Button für den Rhythmus SHALL ein Rhythmus-Symbol statt „…“ zeigen, weil er kein Mehr-Menü öffnet. Bei reduzierter Bewegung MUST das Scrollen zu Kalender und Tageswerten springen statt zu gleiten.

#### Scenario: Tag im Monatskalender wählen
- **GIVEN** die Übersicht zeigt den Monatskalender
- **WHEN** der Nutzer den 14. antippt
- **THEN** gibt das Gerät Auswahl-Haptik und der Tag ist für VoiceOver ausgewählt

#### Scenario: Reduzierte Bewegung
- **GIVEN** in iOS ist „Bewegung reduzieren“ aktiv
- **WHEN** der Nutzer einen Tag im Monatskalender wählt
- **THEN** springt die Seite zu den Werten des Tages, ohne zu gleiten

### Requirement: Beschriftung in der Übersicht

Die Kalorienzahlen der Ernährungskarte SHALL mit „kcal“ beschriftet sein. Eine Übersichtskarte ohne Ziel MUST NOT als Button mit Pfeil erscheinen. Der Gewichtsverlauf SHALL als Textalternative Zeitraum, ersten und letzten Wert sowie Minimum und Maximum nennen statt jeden Punkt.

#### Scenario: Kalorien beschriftet
- **GIVEN** die Ernährungskarte mit Kalorienziel
- **WHEN** sie erscheint
- **THEN** stehen unter den Zahlen „kcal gegessen“, „kcal übrig“ und „kcal Ziel“

#### Scenario: Gewichtsverlauf für VoiceOver
- **GIVEN** die Gewichtskarte zeigt zwei Messungen, 82 kg und 81,5 kg
- **WHEN** VoiceOver das Diagramm vorliest
- **THEN** hört der Nutzer Anzahl, Zeitraum mit erstem und letztem Wert sowie niedrigsten und höchsten Wert

### Requirement: Körperzusammensetzung in der Gewichtskarte

Die Gewichtskarte SHALL unter dem Gewichtsverlauf den letzten Körperfettwert und die letzte fettfreie Masse in der Kontoeinheit des Zeitraums zeigen, jeweils mit der Veränderung seit der ersten Messung im Zeitraum. Ein lokal gespeicherter Wert von heute MUST den Dashboard-Wert ersetzen. Ohne Messung im Zeitraum MUST die Zeile fehlen.

#### Scenario: Waagenwerte im Zeitraum
- **GIVEN** im Zeitraum zwei Messungen mit 23,8 % und 23,0 % Körperfett sowie 62,59 kg und 62,79 kg fettfreie Masse
- **WHEN** die Gewichtskarte erscheint
- **THEN** stehen dort „Körperfett 23 %“ mit „−0,8 %-Punkte“ und „Fettfreie Masse 62,8 kg“ mit „+0,2 kg“

#### Scenario: Keine Waage
- **GIVEN** im Zeitraum gibt es keine Messung der Körperzusammensetzung
- **WHEN** die Gewichtskarte erscheint
- **THEN** zeigt sie weder Körperfett noch fettfreie Masse

### Requirement: Körperzusammensetzung im Check-in des Tages

Der Check-in eines Tages im Kalender SHALL Körperfett und fettfreie Masse als eigene beschriftete Zeilen unter dem Gewicht zeigen; heute stehen sie wie das Gewicht in der Gewichtskarte, sobald diese erscheint. Bei großer Schrift MUST nichts überlaufen.

#### Scenario: Vergangener Tag mit Waage
- **GIVEN** der Check-in von gestern hat 23 % Körperfett und 62,79 kg fettfreie Masse
- **WHEN** der Nutzer gestern im Kalender wählt
- **THEN** zeigt der Check-in die Zeilen „Körperfett 23 %“ und „Fettfreie Masse 62,8 kg“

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

Die Übersicht SHALL höchstens eine Signaltaste zeigen. Ist heute ein Training offen, steht es als Jetzt-Panel: Kicker „HEUTE · TRAINING“, Planname groß, die Übungen und „Training starten“ als Signaltaste. Läuft eines, trägt es die Leiste über der Tableiste; die Übersicht nennt es nur als kurze Zeile ohne Zeit und Taste. In beiden Fällen bleibt „Check-in eintragen“ tonal. Sonst MUST es die Signaltaste sein, ohne Jetzt-Panel und Glow. Daneben trägt nur der Kalorienbogen Signal.

#### Scenario: Offenes Training ohne Check-in
- **GIVEN** heute ist Push offen und das letzte Gewicht ist von gestern
- **WHEN** der Nutzer die Übersicht öffnet
- **THEN** steht Push als Jetzt-Panel mit „Training starten“ als einziger Signaltaste, und „Check-in eintragen“ ist tonal

#### Scenario: Ruhetag ohne Check-in
- **GIVEN** heute ist Ruhetag und das letzte Gewicht ist von gestern
- **WHEN** der Nutzer die Übersicht öffnet
- **THEN** ist „Check-in eintragen“ die einzige Signaltaste

#### Scenario: Ruhetag mit Check-in
- **GIVEN** heute ist Ruhetag und der Check-in von heute ist erfasst
- **WHEN** der Nutzer die Übersicht öffnet
- **THEN** gibt es keine Signaltaste, kein Jetzt-Panel und keinen Glow, nur die Füllung des Kalorienbogens trägt Signal

#### Scenario: Glow in Mitternacht
- **GIVEN** die Farbwelt Mitternacht im Dunkelmodus und heute ist Push offen
- **WHEN** der Nutzer die Übersicht öffnet
- **THEN** trägt nur das Jetzt-Panel einen Glow, mit „Kontrast erhöhen“ keiner

#### Scenario: Laufendes Training ohne Check-in
- **GIVEN** Push läuft minimiert und das letzte Gewicht ist von gestern
- **WHEN** der Nutzer die Übersicht öffnet
- **THEN** steht „Push · läuft“ als kurze Zeile ohne Zeit, ohne Taste und ohne Glow, die Zeit steht nur in der Leiste, und „Check-in eintragen“ ist tonal

### Requirement: Ziel und Zeitraum im Gewichtsverlauf

Der Gewichtsverlauf in Übersicht und Check-in SHALL unter der Grafik den Zeitraum vom ersten bis zum letzten Messtag nennen. Liegt das Zielgewicht in den Messwerten oder höchstens die halbe Spanne (mindestens 1 kg) daneben, SHALL die Skala es einschließen und eine gestrichelte Ziellinie mit „Ziel 82 kg“ zeigen; sonst zeigt „Ziel … ↓“ bzw. „↑“ die Richtung. Im Check-in gilt das lokale Ziel. VoiceOver MUST das Ziel mitnennen. Es gibt keine Prognose; darüber steht der Ziel-Fortschritt.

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

#### Scenario: Ziel-Fortschritt im Gewichtspanel
- **GIVEN** das Dashboard kennt das Ziel Abnehmen 84 → 78 kg seit 1. Oktober, und heute sind 82,4 kg lokal gesichert
- **WHEN** der Nutzer die Übersicht öffnet
- **THEN** steht unter Anzeige und Alter „noch 4,4 kg bis 78 kg“ mit „26 % geschafft“ und der Bewertung, erst darunter der Verlauf

#### Scenario: Lokal geändertes Ziel
- **GIVEN** der Nutzer hat lokal ein Zielgewicht von 80 kg gesichert, das Dashboard kennt noch 78 kg
- **WHEN** die Übersicht erscheint
- **THEN** zeigt das Gewichtspanel keinen Ziel-Fortschritt, bis das Dashboard das neue Ziel kennt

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

### Requirement: Kalender in der Reihenfolge

Im Rhythmus-Modus Reihenfolge MUST der Monatskalender keine Markierungen „Geplant“ und „Verpasst“ zeigen, und die Legende MUST sie nicht nennen. Die Plan-Karte eines vergangenen Tages zeigt nur beendete Trainings, ein künftiger Tag ohne Eintrag „Nichts geplant“, und heute das Panel aus der Anforderung „Heute-Karte in der Reihenfolge“ von `training-schedule`.

#### Scenario: Monat in der Reihenfolge
- **GIVEN** die Reihenfolge A, B, C, gestern wurde A beendet, vorgestern nichts
- **WHEN** der Nutzer den Monatskalender öffnet
- **THEN** trägt gestern die Markierung Krafttraining, vorgestern keine Markierung, und die Legende nennt weder „Geplant“ noch „Verpasst“

### Requirement: Karte Deine Woche

Die Übersicht SHALL nur für heute oben „Deine Woche“ mit Zeitraum der Vorwoche, Kennzahl-Kacheln im 2×2-Raster und Trainingsstreifen zeigen, von Montag bis Sonntag, wenn die Vorwoche Daten hat und diese Woche auf dem Gerät weder geöffnet noch per × geschlossen wurde. Tippen MUST das Sheet „Wochenrückschau“ öffnen. Der Merker MUST lokal je Gerät und Konto liegen und DARF NICHT synchronisiert werden.

#### Scenario: Montag
- **GIVEN** die Vorwoche hat Trainings mit Wochenziel, Ernährung mit Zielen und Gewicht mit Vorwoche
- **WHEN** der Nutzer am Montag die Übersicht für heute öffnet
- **THEN** steht oben die Karte „Deine Woche“ mit dem Zeitraum der Vorwoche, vier Kacheln und dem Trainingsstreifen

#### Scenario: Geschlossen
- **GIVEN** der Nutzer hat die Karte am Dienstag per × geschlossen
- **WHEN** er am Donnerstag die Übersicht öffnet
- **THEN** fehlt die Karte, und ab dem nächsten Montag erscheint die Karte der dann abgeschlossenen Woche

#### Scenario: Ohne Daten oder anderer Tag
- **GIVEN** die Vorwoche hat keine Daten oder der Nutzer sieht sich gestern an
- **WHEN** die Übersicht angezeigt wird
- **THEN** erscheint keine Karte „Deine Woche“

#### Scenario: Nur Cardio, Schritte oder Wasser
- **GIVEN** die Vorwoche hat nur Schritte
- **WHEN** der Nutzer am Montag die Übersicht öffnet
- **THEN** zeigt die Karte „Cardio, Schritte und Wasser ansehen“ statt Kacheln und keinen Trainingsstreifen

### Requirement: Karte Dein Jahr

Vom 1. bis 31. Januar SHALL die Übersicht für heute über „Deine Woche“ die Karte „Dein <Vorjahr> ist fertig.“ zeigen, wenn das Vorjahr mindestens 5 Trainingstage hat und die Karte auf dem Gerät nicht per × ausgeblendet wurde. Tippen MUST den Jahresrückblick öffnen und lässt die Karte stehen. Der Merker MUST lokal je Gerät und Konto liegen und DARF NICHT synchronisiert werden. Ihre Fläche nutzt die Farben des Rückblicks und zählt nicht als Signal.

#### Scenario: Zeitraum
- **GIVEN** 2026 hat 58 Trainingstage
- **WHEN** der Nutzer die Übersicht am 1. oder 31. Januar 2027 öffnet
- **THEN** steht dort „Dein 2026 ist fertig.“ über „Deine Woche“, am 31. Dezember 2026 und 1. Februar 2027 nicht

#### Scenario: Ausgeblendet
- **GIVEN** der Nutzer hat die Karte per × ausgeblendet
- **WHEN** er die App am nächsten Tag neu startet
- **THEN** fehlt die Karte, und im Januar des Folgejahres erscheint die nächste

### Requirement: Aktivitätsausgleich auf der Ernährungskarte

Ist der Aktivitätsausgleich eines Tages nicht 0, SHALL die Ernährungskarte der Übersicht das Ziel einschließlich Ausgleich zeigen und darunter klein „inkl. +390 Aktivität“ bzw. „inkl. −135 Aktivität“. Bei 0 oder ausgeschaltetem Ausgleich MUST kein Zusatz stehen.

#### Scenario: Ziel mit Aktivitätsausgleich
- **GIVEN** Ruhetag-Ziel 2.730 kcal und ein Ausgleich von −135 kcal für heute
- **WHEN** die Übersicht erscheint
- **THEN** zeigt die Karte 2.595 kcal als Ziel und darunter „inkl. −135 Aktivität“

#### Scenario: Ohne Ausgleich kein Zusatz
- **GIVEN** der Ausgleich ist aus oder 0 kcal
- **WHEN** die Übersicht erscheint
- **THEN** zeigt die Karte das Ziel der Tagesart ohne Zusatz

### Requirement: Karte Heute wichtig

Die Übersicht SHALL für heute unter dem Trainingspanel höchstens eine Karte „Heute wichtig“ zeigen, in dieser Rangfolge: Deload, kurze Nacht, Ruhepuls und HRV auffällig, nachholbares verpasstes Training, Stagnation. Übungshinweise MUST Übungen der heute offenen Pläne betreffen, bei mehreren je Übung nach dem ersten Plan mit ihr, und fehlen, wenn „Vorschläge als Vorwerte“ aus ist. Bei laufendem oder heute beendetem Training MUST die Karte fehlen. Sie DARF keine Signaltaste tragen.

#### Scenario: Mehrere Hinweise treffen zu
- **GIVEN** heute ist „Pull“ offen, Kreuzheben daraus braucht einen Deload, und „Push“ vom Montag ist verpasst
- **WHEN** der Nutzer die Übersicht für heute öffnet
- **THEN** steht unter dem Trainingspanel nur die Karte „Kreuzheben: leichter trainieren“ mit Begründung und „Analyse ansehen“

#### Scenario: Kurze Nacht
- **GIVEN** der Check-in von heute nennt 360 Minuten Schlaf, und die Schlafbremse hält das Gewicht bei zwei Übungen des offenen Plans
- **WHEN** die Übersicht erscheint
- **THEN** nennt die Karte „Kurze Nacht: Gewicht halten“ die Schlafdauer und beide Übungen; bei 361 Minuten fehlt dieser Hinweis

#### Scenario: Verpasstes Training am Ruhetag
- **GIVEN** heute ist Ruhetag und das jüngste verpasste Training liegt höchstens 7 Tage zurück
- **WHEN** der Nutzer „Optionen ansehen“ und dann „Heute nachholen“ wählt
- **THEN** liegt das Training auf heute und der Hinweis verschwindet sofort; vor 8 Tagen Verpasstes erscheint nie

#### Scenario: Übung ist heute nicht dran
- **GIVEN** nur eine Übung, die nicht im heute offenen Plan steht, braucht einen Deload
- **WHEN** die Übersicht erscheint
- **THEN** fehlt die Karte

#### Scenario: Vorschläge ausgeschaltet
- **GIVEN** „Vorschläge als Vorwerte“ ist aus, eine Übung von heute braucht einen Deload und ein Training ist nachholbar
- **WHEN** die Übersicht erscheint
- **THEN** zeigt die Karte nur das verpasste Training

#### Scenario: Analyse nicht berechenbar
- **GIVEN** die Trainingsanalyse lässt sich nicht berechnen
- **WHEN** die Übersicht erscheint
- **THEN** steht dort keine Fehlermeldung, und höchstens der Hinweis auf ein verpasstes Training ist möglich

#### Scenario: Ruhepuls und HRV auffällig
- **GIVEN** die Erholungsbremse hält heute das Gewicht bei zwei Übungen des offenen Plans, Ruhepuls 62 bpm bei Schnitt 56 und HRV 38 ms bei Schnitt 52
- **WHEN** die Übersicht erscheint
- **THEN** nennt die Karte „Ruhepuls und HRV auffällig: Gewicht halten“ beide Werte mit Schnitt und beide Übungen

#### Scenario: Zwei offene Trainings
- **GIVEN** heute ist „Pull“ dran, „Push“ liegt nach einem Verschieben auch auf heute, und nur Bankdrücken aus „Push“ braucht einen Deload
- **WHEN** die Übersicht erscheint
- **THEN** zeigt die Karte „Bankdrücken: leichter trainieren“

### Requirement: Tageshinweis ausblenden

× SHALL alle Tageshinweise bis zum nächsten lokalen Tag ausblenden. Der Merker MUST lokal je Gerät und Konto liegen und DARF NICHT synchronisiert werden.

#### Scenario: Für heute ausgeblendet
- **GIVEN** die Karte zeigt einen Deload und ein Training ist verpasst
- **WHEN** der Nutzer × antippt und die App neu startet
- **THEN** fehlt die Karte bis zum nächsten lokalen Tag, auch für den niedrigeren Rang; danach wird neu geprüft

#### Scenario: Anderes Konto
- **GIVEN** Konto A hat den Hinweis heute ausgeblendet
- **WHEN** sich Konto B auf demselben Gerät anmeldet
- **THEN** zeigt dessen Übersicht ihren eigenen Hinweis

#### Scenario: Speichern schlägt fehl
- **GIVEN** der Merker lässt sich nicht speichern
- **WHEN** der Nutzer × antippt
- **THEN** bleibt die Karte bis zum Neustart der App ausgeblendet, ohne Fehlermeldung

### Requirement: Karte Erste Schritte

Für ein Konto ohne Plan, Training, Check-in und Ernährungsziel nach dem ersten vollständigen Abgleich SHALL die Übersicht heute die Karte „Erste Schritte“ mit persönlichen Daten, Trainingsplan, erstem Gewicht und Ernährungsziel zeigen. Erledigte Schritte MUST sich aus den Daten ergeben. Sind alle erledigt oder tippt der Nutzer ×, MUST sie auf diesem Gerät für das Konto dauerhaft verschwinden.

#### Scenario: Neues Konto
- **GIVEN** ein leeres Konto
- **WHEN** der erste Abgleich vollständig ist
- **THEN** zeigt die Übersicht unter „Deine Woche“ und über den Tagespanels „Erste Schritte“ mit „0 von 4“, an anderen Tagen nicht

#### Scenario: Bestehendes Konto
- **GIVEN** ein Konto mit einem Plan, einem beendeten Training, einem Check-in oder einem Ernährungsziel
- **WHEN** der Abgleich nach dem Update vollständig ist
- **THEN** erscheint die Karte nie, auch nicht nach dem Löschen dieser Daten

#### Scenario: Haken folgen den Daten
- **GIVEN** die Karte ist sichtbar
- **WHEN** ein Gewicht aus Apple Health oder ein Plan über den Sync dazukommt
- **THEN** ist der Schritt erledigt und nicht mehr antippbar; wird der einzige Plan archiviert, ist er wieder offen

#### Scenario: Ernährungsziel ohne Körperziel
- **GIVEN** die Karte ist sichtbar und es gibt kein Körperziel
- **WHEN** der Nutzer „Ernährungsziel berechnen“ antippt
- **THEN** öffnet sich der Zieleditor, der nach dem Sichern den Rechner anbietet; mit Körperziel öffnet sich der Rechner direkt

#### Scenario: Dauerhaft weg
- **GIVEN** der Nutzer hat × getippt oder alle vier Schritte erledigt
- **WHEN** er die App neu startet oder später Daten löscht
- **THEN** bleibt die Karte weg, und ein anderes Konto auf dem Gerät ist davon unabhängig

### Requirement: Pause in der Übersicht

Ein Pausentag SHALL in der Plan-Karte „Pause“ mit ihrem letzten Tag zeigen, darunter nur Trainings, die nicht entfallen, in jedem Modus. Im Monatskalender MUST er keine Markierung „Geplant“ oder „Verpasst“ tragen. Ist heute Pause, MUST die Karte „Heute wichtig“ fehlen.

#### Scenario: Künftiger Pausentag
- **GIVEN** am Freitag ist Beine geplant, und eine Pause geht von Donnerstag bis Sonntag
- **WHEN** der Nutzer Freitag antippt
- **THEN** zeigt die Plan-Karte „Pause“ mit „Bis So.“ und nicht „Beine“, und der Freitag trägt keine Markierung

#### Scenario: Kein Hinweis in der Pause
- **GIVEN** Push vom Montag ist verpasst, und heute beginnt eine Pause
- **WHEN** der Nutzer die Übersicht für heute öffnet
- **THEN** fehlt die Karte „Heute wichtig“
