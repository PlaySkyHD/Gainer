## ADDED Requirements

### Requirement: Einstiege des Bedarfsrechners

Die App MUST genau einen Bedarfsrechner haben, der am aktiven Körperziel rechnet. Unter Essen SHALL der Ziel-Editor nur die Zeile „Aus Körperziel neu berechnen“ zeigen, die denselben Rechner öffnet. Ohne aktives Körperziel MUST die Zeile deaktiviert sein und „Lege zuerst ein Körperziel an.“ erklären.

#### Scenario: Ohne Körperziel

- **GIVEN** kein aktives Körperziel
- **WHEN** der Nutzer den Ziel-Editor öffnet
- **THEN** ist „Aus Körperziel neu berechnen“ deaktiviert und erklärt „Lege zuerst ein Körperziel an.“

#### Scenario: Mit Körperziel

- **GIVEN** ein aktives Körperziel
- **WHEN** der Nutzer im Ziel-Editor „Aus Körperziel neu berechnen“ antippt
- **THEN** schließt der Editor und der Bedarfsrechner öffnet sich

### Requirement: Ablauf des Bedarfsrechners

Der Rechner MUST eine scrollbare Seite sein: Profil, Aktivität, Ziel, Ergebnis und Übernahme. Aktivität SHALL „Genau“ (Standard: Alltagsstufe und änderbare Einheiten, Herleitung als Fußnote) oder „Schnell“ (Aktivitätsstufe) sein. Die Richtung MUST aus dem Körperziel kommen; die Rate ist „Langsam“, „Moderat“ (Standard) oder „Schnell“, beim Halten keine. Das Ergebnis MUST live Verbrauch, Anpassung, Tagesziele, Makros, Warnungen, Vergleichsformeln und Quellen zeigen.

#### Scenario: Ergebnis im Genau-Modus

- **GIVEN** Mann, 22 Jahre, 180,9 cm, Check-in 80,47 kg, Körperziel Aufbau, überwiegend sitzend, 2 × 75 min Krafttraining moderat
- **WHEN** der Rechner mit Rate „Moderat“ rechnet
- **THEN** zeigt er Gesamtumsatz 2.587 kcal, Anpassung „+10 % · +259 kcal“, Ziel Ruhetag 2.730 kcal und Ziel Trainingstag 3.138 kcal

#### Scenario: Schnell-Modus

- **WHEN** der Nutzer „Schnell“ und eine Aktivitätsstufe wählt
- **THEN** zeigt das Ergebnis nur „Ziel“ ohne Ruhetag

### Requirement: Fehlende Angaben im Bedarfsrechner

Fehlen Profilangaben, MUST der Rechner statt eines Ergebnisses „Profil vervollständigen“ zeigen, das „Persönliche Daten“ öffnet. Fehlt ein Gewicht im Check-in, SHALL der Nutzer es im Rechner eintragen. Unter 18 Jahren MUST ein Hinweis statt eines Ergebnisses stehen. Ohne Schritte bleibt die Alltagsstufe ungewählt, ohne Trainings die Liste leer. Gewicht und Körperfett im Rechner MUST nur für die Rechnung gelten.

#### Scenario: Profil fehlt

- **GIVEN** Geburtsdatum, Größe oder Geschlecht fehlen
- **WHEN** der Rechner öffnet
- **THEN** gibt es kein Ergebnis und keine Übernahme, nur „Profil vervollständigen“
- **AND** nach dem Eintragen in „Persönliche Daten“ erscheint das Ergebnis

#### Scenario: Unter 18 Jahren

- **GIVEN** der Nutzer ist 16 Jahre alt
- **WHEN** alle anderen Angaben vorliegen
- **THEN** steht ein Hinweis auf das Mindestalter 18 statt eines Ergebnisses

### Requirement: Berechnetes Ziel übernehmen

„Als Zielphase übernehmen“ MUST eine berechnete Zielphase ab heute speichern: Eingabe in Gramm, Salz und Ballaststoffe als Standard, Körperziel-ID und Herleitung in einem Schreibvorgang mit denselben Werten. Im Genau-Modus ist das Hauptziel der Trainingstag und `restDay` der Ruhetag, im Schnell-Modus gibt es kein `restDay`. Angepasste Werte MUST gespeichert und als `adjustedByUser` vermerkt werden. Danach schließt das Sheet mit einer Bestätigung.

#### Scenario: Übernahme im Genau-Modus

- **GIVEN** das Ergebnis 3.138 und 2.730 kcal
- **WHEN** der Nutzer übernimmt
- **THEN** gilt ab heute eine Zielphase mit Herkunft `Calculated`, 3.138 kcal und `restDay` 2.730 kcal
- **AND** die Bestätigung lautet „Kalorienziel ab heute: 3.138 / 2.730 kcal“

#### Scenario: Angepasste kcal

- **WHEN** der Nutzer vor der Übernahme 3.300 und 2.800 kcal einträgt
- **THEN** folgen Fett und Kohlenhydrate den neuen kcal, die Zielphase speichert 3.300 und 2.800 kcal, und die Herleitung hat `adjustedByUser`

#### Scenario: Ausdrücklich geänderte Makros

- **WHEN** der Nutzer am Ruhetag 90 g Fett und 300 g Kohlenhydrate einträgt
- **THEN** bleiben genau diese Werte erhalten; weichen kcal und Makro-Energie um mehr als 10 % ab, steht das unter den Werten

### Requirement: Herleitung berechneter Ziele anzeigen

Eine berechnete Zielphase MUST unter Essen „Berechnet · Körperziel …“ mit der Art des Körperziels und ihre Begründung zeigen. Antippen SHALL das Sheet „Herleitung“ öffnen, das die gespeicherte Herleitung nur lesend zeigt: zuerst die übernommenen Ziele, darunter Anpassung, reine Rechnung und Eingaben. Es MUST NOT mit aktuellen Profilwerten neu rechnen.

#### Scenario: Dieselben Zahlen wie beim Berechnen

- **GIVEN** eine übernommene Zielphase aus 3.138 und 2.730 kcal beim Aufbau
- **WHEN** der Nutzer „Berechnet · Körperziel Aufbau“ antippt
- **THEN** zeigt die Herleitung 3.138 und 2.730 kcal und Gesamtumsatz 2.587 kcal, auch nach einer Änderung des Profils

### Requirement: Gespeicherte Eingaben des Bedarfsrechners

Beim Öffnen MUST der Rechner Modus, Alltags- oder Aktivitätsstufe, Rate und Einheiten samt Herkunft aus der Herleitung der aktuellen berechneten Zielphase übernehmen, ohne zusätzlichen Speicher. Ohne berechnete Zielphase gelten die Aktivitätsvorschläge. Eine vorgegebene Anpassung SHALL die Übernahme der ersten vollständigen Rechnung vorbelegen können.

#### Scenario: Erneut öffnen

- **GIVEN** eine übernommene Zielphase mit „Überwiegend sitzend“ und 2 × 75 min Krafttraining
- **WHEN** der Nutzer den Rechner wieder öffnet
- **THEN** sind diese Eingaben gewählt und das Ergebnis ist wieder 3.138 und 2.730 kcal
