## ADDED Requirements

### Requirement: Teilen-Link für Woche und Monat

`POST /api/v1/share-links` SHALL außerdem Links für eine abgeschlossene Woche (`kind = week`, `localDate` ist der Montag) und einen abgeschlossenen Monat (`kind = month`, `localDate` ist der Monatserste) des Nutzers der Sitzung erstellen. Ein anderes Datum oder ein nicht abgeschlossener Zeitraum MUST 400 `share_link_invalid` liefern, ein Zeitraum ohne Training, Cardio, Ernährungseintrag, Schritte und Gewicht 404 `share_link_period_empty`.

#### Scenario: Abgeschlossene Woche
- **GIVEN** heute ist Donnerstag, der 10. Dezember 2026, und Nutzer A hat in der Woche ab Montag, 30. November, trainiert
- **WHEN** die App einen Link mit `kind = week` und `localDate = 2026-11-30` erstellt
- **THEN** antwortet die API mit 201 und einem Pfad unter `/s/`

#### Scenario: Laufende Woche
- **GIVEN** heute ist Donnerstag, der 10. Dezember 2026
- **WHEN** die App einen Link mit `kind = week` und `localDate = 2026-12-07` erstellen will
- **THEN** antwortet die API mit 400 `share_link_invalid` und es entsteht kein Link

#### Scenario: Kein Monatserster
- **WHEN** die App einen Link mit `kind = month` und `localDate = 2026-11-15` erstellen will
- **THEN** antwortet die API mit 400 `share_link_invalid`

#### Scenario: Leerer Monat
- **GIVEN** Nutzer A hat im Oktober 2026 keine Daten
- **WHEN** die App einen Link für diesen Monat erstellen will
- **THEN** antwortet die API mit 404 `share_link_period_empty` und es entsteht kein Link

#### Scenario: Fremde Daten zählen nicht
- **GIVEN** nur Nutzer B hat im November 2026 trainiert
- **WHEN** Nutzer A einen Link für November erstellen will
- **THEN** antwortet die API mit 404 `share_link_period_empty`

### Requirement: Ansicht Woche

Die Seite einer Woche SHALL zeigen: Kopf (Art „Woche“, Überschrift aus Krafttrainings, Cardio und Eiweiß-Tagen, Zeitraum, Befunde Bestwert und Volumen zur Vorwoche), Kennzahlen, „Die Woche Tag für Tag“ (Kalorien im Ziel bei ±5 %), „Makros je Tag“ mit Strich am Tagesziel, „Kurz erklärt“, „Muskeln der Woche“, „Eiweißquellen“ und „Einheiten“ mit Energie und ihrer Herkunft.

#### Scenario: Überschrift der Woche
- **GIVEN** eine Woche mit 4 Krafttrainings, 2 Läufen und Eiweiß im Ziel an 6 von 7 erfassten Tagen
- **WHEN** die Seite gerendert wird
- **THEN** lautet die Überschrift „KW 49: 4 Krafttrainings, 2 Läufe und Protein an 6 von 7 Tagen“

#### Scenario: Tag knapp im Ziel
- **GIVEN** ein Tag mit 3.140 kcal bei 3.000 kcal Ziel
- **WHEN** die Seite gerendert wird
- **THEN** steht bei diesem Tag „im Ziel“, bei 3.160 kcal „darüber“

#### Scenario: Muskeln im Bereich
- **GIVEN** eine Woche mit 9 trainierten Muskeln, davon 5 mit 10 bis 20 Sätzen
- **WHEN** die Seite gerendert wird
- **THEN** lautet die Überschrift von „Muskeln der Woche“ „5 von 9 Muskeln im Bereich von 10 bis 20 Sätzen“

#### Scenario: Energie einer Einheit
- **GIVEN** ein Lauf mit 420 kcal von der Apple Watch und ein Krafttraining ohne Energie
- **WHEN** die Seite gerendert wird
- **THEN** zeigt „Einheiten“ beim Lauf „420 kcal · Apple Watch“ und beim Krafttraining „keine Angabe“

### Requirement: Kurz erklärt

Der Abschnitt „Kurz erklärt“ SHALL je Thema einen Satz zeigen: Kalorien (Ø, Ziel, Summe der Abweichung, „rund x g Körperfett“ bei 7.700 kcal je kg), Eiweiß (Ø, Tage unter 90 % des Ziels), Kohlenhydrate (Ø, höchster Tag mit Training), Fett (Ø mit Ziel) und Erfasst (Tage, Ø Mahlzeiten, Median der ersten und letzten Uhrzeit). Ohne Daten MUST die Zeile fehlen; Tage ohne Eintrag MUST NOT als 0 zählen.

#### Scenario: Kalorien unter dem Ziel
- **GIVEN** fünf erfasste Tage mit je 300 kcal unter dem Ziel und zwei Tage ohne Eintrag
- **WHEN** die Seite gerendert wird
- **THEN** nennt die Zeile Kalorien 1.500 kcal unter dem Ziel und „rund 190 g Körperfett“, und der Ø rechnet nur über die fünf Tage

#### Scenario: Woche ohne Ernährung
- **GIVEN** eine Woche mit Training, aber ohne Ernährungseintrag
- **WHEN** die Seite gerendert wird
- **THEN** fehlt „Kurz erklärt“ ganz

### Requirement: Ansicht Monat

Die Seite eines Monats SHALL zeigen: Kopf (Art „Monat“, Überschrift aus Trainings, Cardio und mit Körpergewicht der Änderung, Befunde Kraftsteigerung, Gewichtstempo und Einheiten je Woche), Kennzahlen, Kalender Mo–So (Kraft als Fläche nach Volumen, Cardio als Punkt), „Volumen je Woche“, „Grundübungen“ (fünf mit den meisten Arbeitssätzen, 1RM ca. erste und letzte Einheit), „Gewicht“ mit 7-Tage-Schnitt und Zielkorridor, „Ernährung im Schnitt“ und mit dem Schalter die Eiweißquellen des Monats.

#### Scenario: Überschrift des Monats
- **GIVEN** ein November mit 15 Krafttrainings, 8 Läufen und einem 7-Tage-Schnitt von 81,2 kg am Anfang und 82,0 kg am Ende
- **WHEN** Nutzer A einen Link mit Körpergewicht erstellt
- **THEN** lautet die Überschrift „November: 15 Trainings, 8 Läufe, 0,8 kg zugelegt“, ohne Körpergewicht „November: 15 Trainings, 8 Läufe“

#### Scenario: Grundübung gesteigert
- **GIVEN** im November war Bankdrücken die Übung mit den meisten Arbeitssätzen, 1RM ca. in der ersten Einheit 100 kg und in der letzten 105 kg
- **WHEN** die Seite gerendert wird
- **THEN** zeigt „Grundübungen“ Bankdrücken mit 100 kg, 105 kg und „+5 %“, und ein Befund nennt die Steigerung

#### Scenario: Ernährung teilweise erfasst
- **GIVEN** ein November mit Einträgen an 24 von 30 Tagen
- **WHEN** die Seite gerendert wird
- **THEN** steht bei „Ernährung im Schnitt“ „an 24 von 30 Tagen erfasst“ und die Mittelwerte rechnen nur über diese 24 Tage

### Requirement: Inhalte von Woche und Monat

Woche und Monat SHALL nur die Schalter „Eiweißquellen“ (gespeichert als Mahlzeiten, Standard an) und „Körpergewicht“ (Standard aus) haben. Notizen MUST aus bleiben. Ohne Eiweißquellen MUST die Momentaufnahme keine Lebensmittelnamen enthalten. Ohne Körpergewicht MUST sie kein Gewicht, keine g/kg-Werte, keinen Gewichtsabschnitt, keine Gewichtsbefunde und kein Volumen von Übungen mit Körpergewichtsanteil enthalten.

#### Scenario: Woche ohne Eiweißquellen
- **GIVEN** eine Woche mit „Skyr“ als größter Eiweißquelle
- **WHEN** Nutzer A einen Link ohne Eiweißquellen erstellt
- **THEN** enthält die Momentaufnahme „Skyr“ nicht und die Seite zeigt keinen Abschnitt „Eiweißquellen“

#### Scenario: Monat ohne Körpergewicht
- **GIVEN** ein Monat mit Wiegungen und einem aktiven Körperziel
- **WHEN** Nutzer A einen Link ohne Körpergewicht erstellt
- **THEN** enthält die Momentaufnahme weder Gewichte noch Ziel, und Kopf, Kennzahlen und Befunde nennen kein Gewicht

### Requirement: Teilen aus Wochenrückschau und Monatsansicht

Die Wochenrückschau SHALL am Ende die Taste „Woche als Link teilen“ zeigen; in einer Woche, die der Server als leer ablehnt (etwa nur Wasser), MUST sie fehlen. Der Kopf der Monatsansicht SHALL für vergangene Monate ein Teilen-Symbol (VoiceOver „Monat als Link teilen“) zeigen, für den laufenden Monat MUST es fehlen. Das Symbol MUST NOT den Monatsnamen mitten im Wort umbrechen lassen.

#### Scenario: Laufender Monat
- **GIVEN** der Kalender zeigt den laufenden Monat
- **WHEN** der Nutzer den Kopf der Monatsansicht ansieht
- **THEN** fehlt das Teilen-Symbol, und für den Vormonat ist es da

#### Scenario: Monatsname bleibt ganz
- **GIVEN** der Kalender zeigt „September 2026“ auf 320 pt Breite oder mit Textgröße 1,3
- **WHEN** das Teilen-Symbol im Kopf steht
- **THEN** steht „Heute“ in eigener Zeile darunter und kein Wort des Monatsnamens bricht um

#### Scenario: Woche nur mit Wasser
- **GIVEN** in der Vorwoche wurde nur Wasser erfasst
- **WHEN** der Nutzer die Wochenrückschau bis zum Ende ansieht
- **THEN** fehlt „Woche als Link teilen“

### Requirement: Teilen-Sheet für Woche und Monat

Beide Einstiege SHALL das Teilen-Sheet mit Art „Woche“ bzw. „Monat“ und den Schaltern „Eiweißquellen“ und „Körpergewicht“ öffnen, ohne „Notizen“. Bei 404 `share_link_period_empty` MUST das Sheet „In diesem Zeitraum gibt es nichts zu teilen.“ zeigen.

#### Scenario: Sheet einer Woche
- **WHEN** der Nutzer „Woche als Link teilen“ tippt
- **THEN** zeigt das Sheet die Art „Woche“ mit dem Zeitraum, „Eiweißquellen“ ist an, „Körpergewicht“ ist aus und „Notizen“ fehlt

#### Scenario: Leerer Zeitraum im Sheet
- **GIVEN** der Server antwortet beim Anlegen mit 404 `share_link_period_empty`
- **WHEN** das Sheet den Fehler zeigt
- **THEN** steht dort „In diesem Zeitraum gibt es nichts zu teilen.“ ohne Taste zum Wiederholen
