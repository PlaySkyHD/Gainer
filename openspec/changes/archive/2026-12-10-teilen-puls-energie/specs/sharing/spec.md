## ADDED Requirements

### Requirement: Schalter „Puls“

Training und Tag SHALL den Schalter „Puls“ (`includeHeartRate`) kennen, Woche und Monat MUST ihn als aus speichern. Gespeichert wird, was die Seite zeigt: an nur mit Schalter und Pulsreihe in einem geteilten Training. Fehlt das Feld in der REST-Anfrage, MUST es als aus gelten. Ohne wirksamen Puls MUST Momentaufnahme und Seite keinen Pulswert enthalten. Der Fuß nennt „Puls“ unter „Enthalten“, wenn die Seite Puls zeigt, und nie unter „Ausgeblendet“.

#### Scenario: Training mit Puls
- **GIVEN** Nutzer A hat das beendete Training „Push A“ mit Pulsreihe
- **WHEN** die App einen Link mit `includeHeartRate = true` erstellt
- **THEN** zeigt die Liste `includeHeartRate = true` und der Fuß der Seite nennt „Puls“ unter „Enthalten“

#### Scenario: Puls ausgeschaltet
- **GIVEN** dasselbe Training mit Pulsreihe
- **WHEN** die App einen Link mit `includeHeartRate = false` erstellt
- **THEN** enthält die Momentaufnahme kein Pulsobjekt (`heartRate`) und keinen bpm-Wert, nur `include.heartRate = false`, die Seite keinen Pulsabschnitt und der Fuß kein „Puls“, und die übrigen Abschnitte sind dieselben wie mit Puls

#### Scenario: Training ohne Pulsdaten
- **GIVEN** ein beendetes Training ohne Pulsreihe
- **WHEN** ein Link mit `includeHeartRate = true` entsteht
- **THEN** speichert der Link `includeHeartRate = false` und die Seite zeigt keinen Puls

#### Scenario: Ältere App ohne Feld
- **GIVEN** ein Training mit Pulsreihe
- **WHEN** eine App `POST /api/v1/share-links` ohne `includeHeartRate` sendet
- **THEN** gilt der Schalter als aus und die Seite zeigt keinen Puls

### Requirement: Energie im geteilten Training

Die Kennzahlen eines geteilten Trainings, auch im Trainingsteil eines Tages, SHALL die Kachel „Energie“ mit dem gespeicherten Wert aus #820 und seiner Herkunft wie in der App zeigen; eine Schätzung MUST „≈“ vor dem Wert tragen. Ohne Energie MUST die Kachel fehlen. Die Energie MUST auch bei ausgeblendetem Körpergewicht erscheinen.

#### Scenario: Geschätzte Energie
- **GIVEN** ein Training mit 295 kcal, Methode `met`, und ausgeblendetem Körpergewicht
- **WHEN** die Seite gerendert wird
- **THEN** zeigt die Kachel „≈ 295 kcal“ mit „Energie, aus Dauer und Gewicht geschätzt“

#### Scenario: Gemessene Energie
- **GIVEN** ein Training mit 412 kcal, Methode `watch`
- **WHEN** die Seite gerendert wird
- **THEN** zeigt die Kachel „412 kcal“ mit „Energie, Apple Watch“

#### Scenario: Ohne Energie
- **GIVEN** ein Training ohne Energie
- **WHEN** die Seite gerendert wird
- **THEN** fehlt die Kachel „Energie“

### Requirement: Satzabstand je Übung

Jede Übungskarte SHALL „Satzabstand Ø m:ss“ zeigen: (letzter − erster Abhak-Zeitpunkt) / (Anzahl − 1) der Arbeitssätze mit `CompletedAtUtc`, auf ganze Sekunden gerundet (half away from zero). Mit weniger als zwei Zeitpunkten MUST die Zeile fehlen. Der Satzabstand hängt nicht vom Schalter „Puls“ ab.

#### Scenario: Drei Arbeitssätze
- **GIVEN** Bankdrücken mit Arbeitssätzen, abgehakt um 18:10:00, 18:12:10 und 18:14:35, und einem Aufwärmsatz um 18:08:00
- **WHEN** die Seite gerendert wird
- **THEN** zeigt die Karte „Satzabstand Ø 2:18“ (275 s / 2 = 137,5 s, gerundet 138 s)

#### Scenario: Ein Zeitpunkt
- **GIVEN** eine Übung mit nur einem abgehakten Arbeitssatz
- **WHEN** die Seite gerendert wird
- **THEN** fehlt die Zeile „Satzabstand Ø“

### Requirement: Puls im geteilten Training

Mit wirksamem Puls SHALL die Seite, auch im Trainingsteil eines Tages, zeigen: Kachel „Puls Ø“ mit „max. …“, je Arbeitssatz eine Mini-Kurve von 40 s vor bis 90 s nach dem Abhaken, „Puls über das ganze Training“ mit Sätzen als Flächen, die Sätze der Übung mit dem höchsten Spitzenpuls übereinandergelegt und „Erholung je Übung“. Alle Werte MUST aus `WorkoutHeartRate.Analyze` stammen und mit `get_workout_summary` übereinstimmen.

#### Scenario: Werte wie im Assistenten
- **GIVEN** ein Training mit Pulsreihe, Ø 118 bpm, Max 164 bpm, Bankdrücken mit Ø Spitze 142 bpm und Ø Erholung 31 bpm
- **WHEN** ein Link mit Puls entsteht und `get_workout_summary` für dasselbe Training gelesen wird
- **THEN** zeigt die Seite „118 bpm“ mit „Puls Ø, max. 164 bpm“ und bei Bankdrücken „Spitze Ø 142 bpm · Abfall nach 60 s Ø 31 bpm“, und die Momentaufnahme enthält dieselben Zahlen wie `get_workout_summary`

#### Scenario: Höchster Satz
- **GIVEN** der zweite Arbeitssatz Kniebeugen hat mit 171 bpm den höchsten Spitzenpuls, Startpuls 104 bpm
- **WHEN** die Seite gerendert wird
- **THEN** steht „Satz 2 in Kniebeugen trieb den Puls am höchsten: 104 → 171 bpm“ über den übereinandergelegten Kurven der Kniebeugen-Arbeitssätze

#### Scenario: Tag mit Training mit Puls
- **GIVEN** ein Tag mit einem Training mit Pulsreihe und Energie
- **WHEN** ein Link für den Tag mit Puls entsteht
- **THEN** zeigt der Trainingsteil dieselben Puls- und Energieinhalte wie die Seite des Trainings

## MODIFIED Requirements

### Requirement: Ansicht Krafttraining

Die Seite eines Trainings SHALL Kopf (Art „Krafttraining“, Überschrift, Datum mit Start und Ende, bis zu drei Befunde), Kennzahlen (Dauer, Volumen, Arbeitssätze mit Aufwärmsätzen, Bestwerte, Energie, mit Puls „Puls Ø“), Muskelübersicht und je Übung eine Satztabelle zeigen. Überschrift: mit Bestwert „<Titel> mit neuem Bestwert in <Übung>“, sonst mit Vergleich „<Titel> mit <x> % mehr Volumen“ bzw. „weniger“, sonst „<Titel>“.

#### Scenario: Überschrift mit Bestwert
- **GIVEN** ein Training „Push A“ mit neuem 1RM-Bestwert im Bankdrücken, ohne Energie und ohne Pulsreihe
- **WHEN** die Seite gerendert wird
- **THEN** lautet die Überschrift „Push A mit neuem Bestwert in Bankdrücken“ und es gibt keine Energie-Kachel und keinen Puls

### Requirement: Teilen aus Training und Ernährungstag

Ein beendetes Training SHALL unter „Weitere Aktionen“ „Als Link teilen“ anbieten, ein laufendes MUST NOT. Der Ernährungstag SHALL unter „Weitere Aktionen“ „Tag als Link teilen“ anbieten. Beide öffnen das Teilen-Sheet mit Art und Titel, „Inhalte“ (feste Zeile, Schalter „Notizen“, „Körpergewicht“, beim Tag „Mahlzeiten“, mit Pulsdaten „Puls“), „Gültig“ mit „7 Tage“, „30 Tage“ (Standard) und „Bis beendet“, „Anzeigename (optional)“, Hinweis auf die Öffentlichkeit und „Link erstellen“.

#### Scenario: Laufendes Training
- **GIVEN** ein Training läuft
- **WHEN** der Nutzer „Weitere Aktionen“ öffnet
- **THEN** fehlt „Als Link teilen“

#### Scenario: Standardwerte
- **WHEN** der Nutzer das Teilen-Sheet eines Tages öffnet
- **THEN** ist „30 Tage“ gewählt, „Notizen“ und „Körpergewicht“ sind aus und „Mahlzeiten“ ist an

#### Scenario: Training mit Pulsdaten
- **GIVEN** ein beendetes Training mit Pulsreihe
- **WHEN** der Nutzer das Teilen-Sheet öffnet
- **THEN** steht der Schalter „Puls“ eingeschaltet unter „Inhalte“, und „Link erstellen“ sendet `includeHeartRate = true`

#### Scenario: Training ohne Pulsdaten
- **GIVEN** ein beendetes Training ohne Pulsreihe
- **WHEN** der Nutzer das Teilen-Sheet öffnet
- **THEN** fehlt der Schalter „Puls“ und „Link erstellen“ sendet `includeHeartRate = false`

#### Scenario: Tag mit Puls in einem Training
- **GIVEN** an einem Tag hat ein beendetes Training eine Pulsreihe
- **WHEN** der Nutzer das Teilen-Sheet des Tages öffnet
- **THEN** steht der Schalter „Puls“ eingeschaltet unter „Inhalte“
