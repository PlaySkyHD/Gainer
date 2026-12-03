## RENAMED Requirements

- FROM: `### Requirement: Makros in fester Reihenfolge`
- TO: `### Requirement: Farbige Makros in fester Reihenfolge`

## MODIFIED Requirements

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
