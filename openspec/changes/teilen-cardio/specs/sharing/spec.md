## ADDED Requirements

### Requirement: Teilen-Link für eine Cardio-Einheit

`POST /api/v1/share-links` SHALL Links für eine eigene Cardio-Einheit (`kind = cardio`, `cardioSessionId`) mit Strecke oder Distanz erstellen; Liste und Kontoexport MUST `cardioSessionId` liefern. Fremde, unbekannte oder gelöschte Einheiten und eine aufgezeichnete Strecke, die bis 7 Tage nach dem Ende noch nicht beim Server liegt, MUST 404 `share_link_not_found` liefern, eine Einheit ohne Strecke und ohne Distanz 400 `share_link_invalid`.

#### Scenario: Lauf mit Strecke teilen
- **GIVEN** Nutzer A hat einen Lauf über 10 km mit hochgeladener Strecke
- **WHEN** die App `POST /api/v1/share-links` mit `kind = cardio` und der Id des Laufs sendet
- **THEN** antwortet die API mit 201 und einem Pfad unter `/s/`, und die Liste zeigt den Link mit `kind = cardio` und derselben `cardioSessionId`

#### Scenario: Fremde Einheit
- **GIVEN** Nutzer B kennt die Id eines Laufs von Nutzer A
- **WHEN** Nutzer B dafür einen Link erstellen will
- **THEN** antwortet die API mit 404 `share_link_not_found` und es entsteht kein Link

#### Scenario: Einheit ohne Strecke und ohne Distanz
- **GIVEN** Nutzer A hat eine Einheit auf dem Crosstrainer ohne Distanz
- **WHEN** die App dafür einen Link erstellen will
- **THEN** antwortet die API mit 400 `share_link_invalid`

#### Scenario: Strecke noch nicht beim Server
- **GIVEN** ein Lauf von gestern mit aufgezeichneter Strecke, die noch nicht hochgeladen ist
- **WHEN** die App dafür einen Link erstellen will
- **THEN** antwortet die API mit 404 `share_link_not_found`, und nach dem Hochladen entsteht der Link mit Streckenlinie

#### Scenario: Strecke nach 7 Tagen nicht da
- **GIVEN** ein Lauf, der vor 8 Tagen endete, mit aufgezeichneter Strecke, die nie hochgeladen wurde, und 8,0 km Distanz
- **WHEN** die App dafür einen Link erstellt
- **THEN** antwortet die API mit 201, und die Seite zeigt Kopf und Splits ohne Streckenlinie und ohne Höhenprofil

#### Scenario: Ungültige Bezüge
- **WHEN** die App `kind = cardio` ohne `cardioSessionId` oder zusätzlich mit `workoutId` oder `localDate` sendet
- **THEN** antwortet die API mit 400 `share_link_invalid`

### Requirement: Verdeckte Strecke

Die Momentaufnahme MUST NOT geografische Koordinaten enthalten. Punkte mit weniger als 200 m Luftlinie zu Start oder Ziel der Strecke MUST in Linie und Momentaufnahme fehlen, in allen Abschnitten; keine gezeichnete Verbindung MUST näher als 200 m an Start oder Ziel kommen. Der Rest SHALL auf höchstens 500 Punkte vereinfacht in Metern relativ zu seiner Bounding Box stehen, Kilometermarken nur außerhalb der verdeckten Bereiche. Distanz, Splits und Zeiten bleiben die der ganzen Einheit.

#### Scenario: Runde ab der Haustür
- **GIVEN** ein Rundlauf über 10 km, der an derselben Stelle beginnt und endet und nach 5 km noch einmal an ihr vorbeiführt
- **WHEN** Nutzer A ihn teilt
- **THEN** enthält die Momentaufnahme keinen Punkt, der näher als 200 m an Start oder Ziel liegt, auch nicht vom Durchgang nach 5 km, keine Breiten- oder Längengrade und höchstens 500 Punkte
- **AND** die Seite zeigt 10 km und alle 10 Splits

#### Scenario: Strecke ganz im verdeckten Bereich
- **GIVEN** 30 Runden auf einer 400-m-Bahn, deren Punkte alle näher als 200 m an Start oder Ziel liegen
- **WHEN** Nutzer A die Einheit teilt
- **THEN** enthält die Momentaufnahme keinen Streckenpunkt, und die Seite zeigt statt der Linie „Die Strecke liegt ganz im verdeckten Bereich um Start und Ziel.“

#### Scenario: Kein Kartendienst
- **WHEN** ein Link für einen Lauf mit Strecke entsteht und seine Seite abgerufen wird
- **THEN** ruft der Server keinen externen Dienst, und alle `src` und `href` der Seite sind relativ, `data:` oder Anker

### Requirement: Ansicht Cardio

Die Seite einer Cardio-Einheit SHALL Sportart, Datum und Uhrzeit, Distanz (mit Strecke „· GPS“), aktive Zeit, Tempo Ø (auf dem Rad km/h), Anstieg und Energie mit Herkunft zeigen. Mit Strecke folgen die Streckenlinie als SVG ohne Kartenhintergrund, nach Tempo gefärbt wie in der App mit Legende „Farbe der Linie: langsamer bis schneller“, die Splits mit hervorgehobenem schnellsten Kilometer, das Höhenprofil (höchstens 300 Punkte) und die Bestzeiten mit „Neue Bestzeit“.

#### Scenario: Lauf mit Bestzeit
- **GIVEN** ein Lauf über 10 km mit Strecke, Höhe und einer neuen Bestzeit über 5 km
- **WHEN** die Seite abgerufen wird
- **THEN** lautet die Überschrift „Laufen über 10 km mit neuer Bestzeit über 5 km“, und die Seite zeigt Streckenlinie, 10 Splits, Höhenprofil mit Anstieg und Abstieg und „Neue Bestzeit“ bei 5 km
- **AND** sie enthält weder die Id der Einheit noch Koordinaten

#### Scenario: Radfahrt
- **GIVEN** eine Fahrt „Rad draußen“ über 42,0 km in 1:30:00 aktiver Zeit
- **WHEN** die Seite abgerufen wird
- **THEN** steht das Tempo als „28 km/h“ und die Splits zeigen km/h statt min/km

#### Scenario: Einheit nur mit Distanz
- **GIVEN** eine Einheit auf dem Rad-Ergometer mit 20 km Distanz und ohne Strecke
- **WHEN** die Seite abgerufen wird
- **THEN** zeigt sie Kopf, Energie und, mit Puls, die Pulskarte, aber weder Streckenlinie noch Splits noch Höhenprofil

### Requirement: Inhalte einer Cardio-Einheit

Eine Cardio-Einheit SHALL die Schalter „Puls“ (Standard aus) und „Notizen“ (Standard aus) haben; Körpergewicht und Mahlzeiten MUST aus gespeichert werden. Der Fuß nennt unter „Enthalten“ Strecke, Splits, Höhe, Bestzeiten und Energie, soweit vorhanden. Ohne Notizen MUST die Momentaufnahme die Notiz der Einheit nicht enthalten.

#### Scenario: Notiz ausgeblendet
- **GIVEN** ein Lauf mit der Notiz „Knie zwickt“
- **WHEN** Nutzer A ihn ohne Notizen teilt
- **THEN** enthält die Momentaufnahme „Knie zwickt“ nicht, und der Fuß nennt „Notizen“ unter „Ausgeblendet“

#### Scenario: Körpergewicht und Mahlzeiten gesendet
- **WHEN** die App einen Cardio-Link mit `includeBodyWeight = true` und `includeMeals = true` erstellt
- **THEN** speichert der Link beide als aus

### Requirement: Puls in der geteilten Cardio-Einheit

Mit wirksamem Schalter „Puls“ SHALL die Seite Ø- und Max-Puls im Kopf, eine Karte „Puls“ mit Kurve über die aktive Zeit (höchstens 300 Punkte), Zielbereich bzw. Phasen als Band und „Im Zielbereich“ mit Zeit und Anteil sowie die Spalte „Puls“ in den Splits zeigen. Ohne wirksamen Puls MUST die Momentaufnahme keinen bpm-Wert enthalten, auch nicht je Split. Eine Einheit nur mit Ø-Puls ohne Reihe zeigt nur den Ø-Puls.

#### Scenario: Lauf mit Puls und Zielbereich
- **GIVEN** ein Lauf mit Pulsreihe und Zielbereich 140–155 bpm
- **WHEN** Nutzer A ihn mit Puls teilt
- **THEN** zeigt die Seite die Pulskurve mit dem Band 140–155 und „Im Zielbereich“ mit Zeit und Anteil wie im Cardio-Detail der App

#### Scenario: Lauf mit Puls, Schalter aus
- **GIVEN** derselbe Lauf
- **WHEN** Nutzer A ihn ohne Puls teilt
- **THEN** enthält die Momentaufnahme keinen bpm-Wert und die Seite weder Pulskarte noch Pulsspalte

### Requirement: Teilen aus dem Cardio-Detail

Das Detail einer Cardio-Einheit mit Strecke oder Distanz SHALL in der Werkzeugleiste die Taste „Teilen“ zeigen, sonst MUST sie fehlen. Sie öffnet das Teilen-Sheet mit Art „Cardio“, Sportart und Datum, der festen Zeile der Inhalte, mit Strecke dem Hinweis „Start und Ziel sind auf der Strecke immer auf 200 m verdeckt.“, den Schaltern „Puls“ (nur mit Pulsdaten, aus) und „Notizen“ (aus), ohne „Körpergewicht“ und „Mahlzeiten“. „Geteilte Links“ nennt die Art „Cardio“.

#### Scenario: Lauf mit Puls teilen
- **GIVEN** ein Lauf mit Strecke und Pulsreihe
- **WHEN** der Nutzer im Cardio-Detail „Teilen“ tippt
- **THEN** zeigt das Sheet den Hinweis zum Verdecken, „Puls“ und „Notizen“ ausgeschaltet, und „Link erstellen“ sendet `kind = cardio` mit `includeHeartRate = false`

#### Scenario: Einheit ohne Strecke und ohne Distanz
- **GIVEN** eine Einheit auf dem Crosstrainer ohne Distanz
- **WHEN** der Nutzer ihr Detail öffnet
- **THEN** fehlt die Taste „Teilen“

#### Scenario: Einheit noch nicht beim Server
- **GIVEN** der Server antwortet beim Anlegen mit 404 `share_link_not_found`
- **WHEN** der Nutzer „Link erstellen“ für eine Cardio-Einheit tippt
- **THEN** zeigt das Sheet „Die Einheit oder ihre Strecke ist noch nicht beim Server. Bitte gleich noch einmal versuchen.“

## MODIFIED Requirements

### Requirement: Schalter „Puls“

Training, Tag und Cardio SHALL den Schalter „Puls“ (`includeHeartRate`) kennen, Woche und Monat MUST ihn als aus speichern. Gespeichert wird, was die Seite zeigt: an nur mit Schalter und Pulsdaten in einem geteilten Training bzw. der Einheit. Fehlt das Feld in der REST-Anfrage, MUST es als aus gelten. Ohne wirksamen Puls MUST Momentaufnahme und Seite keinen Pulswert enthalten. Der Fuß nennt „Puls“ unter „Enthalten“, wenn die Seite Puls zeigt, und nie unter „Ausgeblendet“.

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

#### Scenario: Cardio ohne Pulsdaten
- **GIVEN** ein Lauf ohne Pulsreihe und ohne Ø-Puls
- **WHEN** ein Link mit `includeHeartRate = true` entsteht
- **THEN** speichert der Link `includeHeartRate = false`
