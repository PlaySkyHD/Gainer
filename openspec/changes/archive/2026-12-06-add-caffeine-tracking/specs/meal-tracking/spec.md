# meal-tracking

## ADDED Requirements

### Requirement: Koffein je Eintrag und Tag

Einträge, Tagesvorlagen-Einträge und Gerichtsbestandteile SHALL optional Koffein in mg pro 100 g speichern. Das System SHALL Koffein mit der Menge skalieren und zur Tagessumme addieren. Einträge ohne Angabe MUST NOT als 0 mg zählen. Werte unter 0 oder über 100 000 mg pro 100 g MUST abgelehnt werden. Das Formular SHALL ein Feld „Koffein (mg pro 100 g)“ unter Ballaststoffe und Salz anbieten.

#### Scenario: Espresso mit Angabe
- **GIVEN** Espresso mit 133 mg Koffein pro 100 g
- **WHEN** der Nutzer 60 g einträgt
- **THEN** zählt der Eintrag 79,8 mg Koffein zur Tagessumme

#### Scenario: Eintrag ohne Angabe
- **GIVEN** ein Eintrag ohne Koffeinangabe und ein Espresso mit 80 mg Koffein
- **WHEN** die Tagessumme berechnet wird
- **THEN** beträgt sie 80 mg Koffein

#### Scenario: Ungültiger Wert
- **WHEN** die App oder der Server −1 oder 100 001 mg Koffein pro 100 g speichern soll
- **THEN** wird der Eintrag nicht gespeichert und das Feld als ungültig gemeldet

### Requirement: Koffein-Abbaukurve

App und Server SHALL die Restmenge zum Zeitpunkt t als Σ dᵢ · 0,5^((t − tᵢ) / h) über Einträge des Tags und des Vortags mit Koffein und tᵢ ≤ t berechnen, gerundet auf ganze mg (0,5 aufrunden). Eine Schlafenszeit vor 12:00 MUST als nach Mitternacht gelten. Beide MUST die Fixture `contracts/fixtures/caffeine-curve.json` erfüllen.

#### Scenario: Beispiel
- **GIVEN** 150 mg Koffein um 15:00 und eine Halbwertszeit von 5 h
- **WHEN** die Restmenge berechnet wird
- **THEN** beträgt sie um 20:00 75 mg und um 01:00 des Folgetags 38 mg

#### Scenario: Restkoffein vom Vortag
- **GIVEN** 200 mg um 22:00 am Vortag und am gewählten Tag kein Koffein
- **WHEN** die Kurve des gewählten Tags berechnet wird
- **THEN** beginnt sie um 00:00 mit 152 mg

### Requirement: Koffein im Ernährungstag

Der Ernährungstag SHALL direkt unter der Tageskarte eine eigene Zeile „Koffein“ mit Tagessumme und „zur Schlafenszeit ~X mg“ zeigen, nur wenn der Tag oder der Vortag Koffein enthält. Tippen MUST ein Sheet öffnen mit Kurve von 00:00 bis 24:00 (bei Schlafenszeit nach Mitternacht bis Schlafenszeit + 1 h), Markierung der Schlafenszeit, Toleranzlinie und immer dem Schätzungshinweis.

#### Scenario: Zeile und Sheet
- **GIVEN** ein Tag mit 150 mg um 15:00, Halbwertszeit 5 h, Schlafenszeit 23:00
- **WHEN** der Nutzer den Tag öffnet und die Zeile antippt
- **THEN** zeigt die Zeile „150 mg“ und „zur Schlafenszeit ~49 mg“ und das Sheet Kurve, Schlafenszeit, Toleranzlinie und „Schätzung. Wie schnell Koffein abgebaut wird, ist sehr individuell (etwa 1,5 bis 9,5 Stunden Halbwertszeit). Keine medizinische Aussage.“

#### Scenario: Kein Koffein
- **GIVEN** weder der Tag noch der Vortag enthält Koffein
- **WHEN** der Nutzer den Tag öffnet
- **THEN** zeigt der Ernährungstag keine Zeile „Koffein“

### Requirement: Koffein-Hinweise

Das Sheet SHALL „Zur Schlafenszeit voraussichtlich über deiner Toleranz“ zeigen, wenn die gerundete Restmenge zur Schlafenszeit über der Toleranz liegt, und einen Hinweis auf den BfR/EFSA-Richtwert von 400 mg, wenn die Tagessumme 400 mg übersteigt. VoiceOver MUST die Kurve als Zusammenfassung aus Tagessumme, Restmenge zur Schlafenszeit und Toleranz lesen; bei großer Schrift MUST das Sheet scrollen.

#### Scenario: Tagesmenge
- **GIVEN** ein Tag mit 401 mg Koffein
- **WHEN** der Nutzer das Sheet öffnet
- **THEN** zeigt es den 400-mg-Hinweis, bei genau 400 mg nicht

#### Scenario: VoiceOver
- **GIVEN** 150 mg um 15:00, Schlafenszeit 23:00, Toleranz 30 mg
- **WHEN** VoiceOver das Diagramm erreicht
- **THEN** liest es Tagessumme 150 mg, zur Schlafenszeit etwa 49 mg und Toleranz 30 mg

## MODIFIED Requirements

### Requirement: Kompatibilität mit älteren Apps

Der Server SHALL Sync-Payloads ohne Ballaststoff- oder Koffeinfelder annehmen und die Werte leer lassen. Die App SHALL Ballaststoffe und Koffein nur senden, wenn ein Wert gesetzt ist. Fehlt einem Eintrag die Uhrzeit, MUST der Server die gespeicherte Uhrzeit derselben Eintrags-ID am Tag behalten, sonst die Standardzeit der Mahlzeit setzen, ohne Konflikt.

#### Scenario: Alte App sendet Eintrag
- **GIVEN** eine App-Version ohne Ballaststoffe und Koffein
- **WHEN** sie einen Tag mit einem Eintrag synchronisiert
- **THEN** speichert der Server den Eintrag mit leeren Ballaststoffen und leerem Koffein und meldet keinen Konflikt

#### Scenario: Alte App ohne Uhrzeit
- **GIVEN** ein Tag mit einem Kaffee um 07:30 und eine App ohne Uhrzeitfeld
- **WHEN** sie den Tag mit dem Kaffee und einem neuen Snack speichert
- **THEN** behält der Kaffee 07:30, der Snack erhält 15:00 und es gibt keinen Konflikt
