## MODIFIED Requirements

### Requirement: Rhythmus anlegen

Der Nutzer SHALL genau einen Trainingsrhythmus anlegen, ändern und löschen können. Ein Rhythmus MUST den Modus Zyklus, Feste Tage oder Reihenfolge haben. Im Zyklus und bei festen Tagen ist jeder Slot ein aktiver Plan oder ein Ruhetag, und mindestens ein Slot MUST ein Plan sein. In der Reihenfolge ist jeder Slot ein Plan. Der Editor schließt mit „Sichern“.

#### Scenario: Nur Ruhetage
- **GIVEN** der Rhythmus-Editor
- **WHEN** der Nutzer einen Zyklus nur aus Ruhetagen sichern will
- **THEN** ist „Sichern“ deaktiviert und der Editor erklärt, dass mindestens ein Plan nötig ist

#### Scenario: Modus wählen
- **GIVEN** der Rhythmus-Editor
- **WHEN** der Nutzer den Modus wählt
- **THEN** stehen „Zyklus“, „Feste Tage“ und „Reihenfolge“ zur Wahl, auch bei größter Schrift ohne abgeschnittenen Text

### Requirement: Heutiges Training im Trainings-Tab

Der Trainings-Tab (Pläne) und die Übersicht SHALL eine Karte für heute zeigen:
- Offenes Training: im Trainings-Tab das Jetzt-Panel mit Kicker „HEUTE“, Plannamen, bis zu drei Übungen des Plans und „Starten“.
- Erledigt: „Heute erledigt: <Plan>“.
- Ruhetag oder pausiert: „Ruhetag“ mit dem nächsten Training und dessen Tag.
- Ohne Rhythmus: „Rhythmus einrichten“.

Die Übungen MUST wie in der Übersicht ermittelt werden; „Starten“ MUST wie aus der Planliste starten.

#### Scenario: Ruhetag
- **GIVEN** heute ist Ruhetag und Donnerstag ist Pull geplant
- **WHEN** der Nutzer den Trainings-Tab öffnet
- **THEN** zeigt die Karte „Ruhetag · Nächstes: Pull am Do“

#### Scenario: Übungen in der Heute-Karte
- **GIVEN** heute ist Push mit Kniebeuge, Bankdrücken, noch einmal Kniebeuge und einer gelöschten Übung geplant
- **WHEN** der Nutzer im Trainings-Tab die Pläne oder das Tagebuch öffnet
- **THEN** nennt die Karte „Kniebeuge · Bankdrücken“ in Planreihenfolge, ohne Doppelte und ohne die unbekannte Übung

### Requirement: Heute-Karte der Übersicht als Panel

In der Übersicht SHALL die Karte für heute bei offenem Training das Jetzt-Panel sein: Kicker „HEUTE · TRAINING“, Planname groß, bis zu drei Übungen des Plans („Kniebeuge · Bankdrücken · Rudern“) und als einzige Taste die Signaltaste „Training starten“; in Mitternacht dunkel trägt es den Glow. Ruhetag und erledigtes Training („Push · erledigt“ mit Haken-Quadrat) stehen als kompakte Zeile ohne Taste und ohne Glow. Ohne Rhythmus steht die tonale Taste „Rhythmus einrichten“.

#### Scenario: Training starten in der Übersicht
- **GIVEN** heute ist Ganzkörper A mit Kniebeuge, Bankdrücken und Rudern geplant und noch offen
- **WHEN** der Nutzer die Übersicht öffnet
- **THEN** zeigt das Jetzt-Panel den Kicker „HEUTE · TRAINING“, darunter „Ganzkörper A“, „Kniebeuge · Bankdrücken · Rudern“ und die Signaltaste „Training starten“

#### Scenario: Erledigt in der Übersicht
- **GIVEN** heute wurde Push aus dem Plan beendet
- **WHEN** der Nutzer die Übersicht öffnet
- **THEN** zeigt das Panel die kompakte Zeile „Push · erledigt“ mit Haken-Quadrat, keine Taste und keinen Glow

### Requirement: Laufendes Training auf der Heute-Karte

Läuft ein Training, SHALL die minimierte Leiste über der Tableiste es mit der Trainingszeit zeigen; die Karte für heute MUST es nur als kurze ruhige Zeile nennen, ohne zweite Zeitanzeige, ohne Taste und ohne Glow: im Trainings-Tab „Läuft: <Titel>“, in der Übersicht unter der Kennung „HEUTE · TRAINING“ „<Titel> · läuft“, je mit dem Zeitzeichen der Leiste. Ein Tipp auf die Zeile MUST das laufende Training öffnen und kein zweites starten.

#### Scenario: Laufendes Training
- **GIVEN** das Training „Ganzkörper A“ läuft minimiert
- **WHEN** der Nutzer die Übersicht öffnet
- **THEN** zeigt die Karte „Ganzkörper A · läuft“ ohne Trainingszeit und ohne „Fortsetzen“, die Zeit steht nur in der Leiste, und ein Tipp auf die Zeile öffnet das Training

#### Scenario: Laufendes Training in den Plänen
- **GIVEN** das Training „Ganzkörper A“ läuft minimiert
- **WHEN** der Nutzer im Trainings-Tab die Pläne öffnet
- **THEN** steht oben „Läuft: Ganzkörper A“ ohne Trainingszeit und ohne Taste, und die Leiste zeigt die Zeit
