## MODIFIED Requirements

### Requirement: Koffein-Abbaukurve

App und Server SHALL die Restmenge zum Zeitpunkt t als Σ dᵢ · 0,5^((t − tᵢ) / h) über alle Einträge mit Koffein und t − 7 Tage ≤ tᵢ ≤ t berechnen, mit Wanduhrzeit über Kalendertage ohne Sommerzeitkorrektur, gerundet auf ganze mg (0,5 aufrunden). Eine Schlafenszeit vor 12:00 MUST als nach Mitternacht gelten. Beide MUST die Fixture `contracts/fixtures/caffeine-curve.json` erfüllen.

#### Scenario: Beispiel
- **GIVEN** 150 mg Koffein um 15:00 und eine Halbwertszeit von 5 h
- **WHEN** die Restmenge berechnet wird
- **THEN** beträgt sie um 20:00 75 mg und um 01:00 des Folgetags 38 mg

#### Scenario: Restkoffein vom Vortag
- **GIVEN** 200 mg um 22:00 am Vortag und am gewählten Tag kein Koffein
- **WHEN** die Kurve des gewählten Tags berechnet wird
- **THEN** beginnt sie um 00:00 mit 152 mg

#### Scenario: Älteres Restkoffein
- **GIVEN** 200 mg um 22:00 zwei Tage vor dem gewählten Tag, Halbwertszeit 10 h, am gewählten Tag kein Koffein
- **WHEN** die Kurve des gewählten Tags berechnet wird
- **THEN** beginnt sie um 00:00 mit 33 mg

#### Scenario: Fenstergrenze
- **GIVEN** 1000 mg genau sieben Tage vor 00:00 des gewählten Tags, Halbwertszeit 10 h
- **WHEN** die unrunde Restmenge berechnet wird
- **THEN** zählt die Dosis um 00:00 noch (etwa 0,0088 mg) und ab 00:01 nicht mehr (0 mg)

### Requirement: Koffein im Ernährungstag

Der Ernährungstag SHALL direkt unter der Tageskarte eine eigene Zeile „Koffein“ mit Tagessumme und „zur Schlafenszeit ~X mg“ zeigen, nur wenn der Tag Koffein enthält oder um 00:00 gerundet mehr als 0 mg Restkoffein wirken. Tippen MUST ein Sheet öffnen mit dem wisch- und zoombaren Koffeinverlauf, der beim Öffnen den Tag von 00:00 bis 24:00 zeigt (bei Schlafenszeit nach Mitternacht bis Schlafenszeit + 1 h), mit Schlafenszeit, Toleranzlinie und immer dem Schätzungshinweis.

#### Scenario: Zeile und Sheet
- **GIVEN** heute 16:00, ein Tag mit 150 mg um 15:00, Halbwertszeit 5 h, Schlafenszeit 23:00
- **WHEN** der Nutzer den Tag öffnet und die Zeile antippt
- **THEN** zeigt die Zeile „150 mg“ und „zur Schlafenszeit ~49 mg“ und das Sheet Kurve, Schlafenszeit, Toleranzlinie und „Schätzung. Wie schnell Koffein abgebaut wird, ist sehr individuell (etwa 1,5 bis 9,5 Stunden Halbwertszeit). Keine medizinische Aussage.“

#### Scenario: Kein Koffein
- **GIVEN** der Tag enthält kein Koffein und um 00:00 wirkt gerundet kein Restkoffein
- **WHEN** der Nutzer den Tag öffnet
- **THEN** zeigt der Ernährungstag keine Zeile „Koffein“

#### Scenario: Restkoffein ohne eigene Einträge
- **GIVEN** ein Tag ohne Einträge, drei Tage zuvor 400 mg um 20:00, Halbwertszeit 10 h
- **WHEN** der Nutzer den Tag öffnet
- **THEN** zeigt der Ernährungstag die Zeile „Koffein“, weil um 00:00 noch etwa 11 mg wirken

## ADDED Requirements

### Requirement: Koffein ohne weiteres Koffein und mit Geplantem

App und Server SHALL eine Hauptlinie M „Ohne weiteres Koffein“ (nur Einträge bis jetzt) und eine Linie P „Mit Geplantem“ (alle Einträge, auch nach jetzt) rechnen; bis jetzt sind beide gleich. Tageswerte (Restmenge zur Schlafenszeit, Toleranzhinweis, Zeile, `get_caffeine`) MUST für heute und vergangene Tage M nutzen, für künftige Tage P. Die Tagessumme MUST alle Einträge des Tags zählen.

#### Scenario: Jetzt-Trennung
- **GIVEN** heute 12:00, geloggt 100 mg um 08:00 und 100 mg um 16:00, Halbwertszeit 5 h, Schlafenszeit 23:00, Toleranz 30 mg
- **WHEN** Zeile und Sheet den heutigen Tag zeigen
- **THEN** steht „zur Schlafenszeit ~13 mg“ mit Hinweis „unter deiner Toleranz“, und „Mit Geplantem“ ergibt zur Schlafenszeit 50 mg

#### Scenario: Künftiger Tag
- **GIVEN** heute 12:00 mit 100 mg um 08:00, morgen 200 mg um 09:00, Halbwertszeit 5 h, Schlafenszeit 23:00
- **WHEN** der Nutzer den morgigen Tag öffnet
- **THEN** zeigen Zeile und Hinweis zur Schlafenszeit etwa 29 mg mit „voraussichtlich“

### Requirement: Koffeinverlauf über mehrere Tage

Die Kurve im Koffein-Sheet SHALL sich horizontal wischen lassen und auf Perioden einrasten: Tag (00:00 bis Kurvenende), Woche (Mo–So) und Monat, umschaltbar per Segment „Tag | Woche | Monat“ und Pinch. Links MUST sie an der Periode des frühesten Koffein-Tags enden, rechts an der spätesten Periode mit jetzt, letztem geplantem Eintrag oder gerundetem Wert > 0, darüber zurückfedern. Tage MUST blockweise nachgeladen werden. Zahlen und Hinweise MUST beim Wischen beim gewählten Tag bleiben.

#### Scenario: Wischen rastet ein
- **GIVEN** das Sheet ist für einen Tag mit Koffein geöffnet
- **WHEN** der Nutzer in „Tag“ nach rechts wischt bzw. in „Woche“ umschaltet
- **THEN** zeigt die Kurve den Vortag bzw. die Woche Montag bis Sonntag des gewählten Tags, und Tagessumme und Tageshinweis bleiben die des gewählten Tags

#### Scenario: Grenzen
- **GIVEN** der früheste Koffein-Eintrag liegt am gewählten Tag
- **WHEN** der Nutzer weiter in die Vergangenheit wischt
- **THEN** federt die Kurve zurück und bleibt auf dem gewählten Tag

#### Scenario: Zurück zum gewählten Tag
- **GIVEN** die sichtbare Periode enthält den gewählten Tag nicht
- **WHEN** der Nutzer „Zu …“ antippt
- **THEN** springt die Kurve zur Periode des gewählten Tags, bei reduzierter Bewegung ohne Animation

### Requirement: Linien und Zugänglichkeit des Koffeinverlaufs

Der Verlauf SHALL ab jetzt die Hauptlinie durchgezogen und „Mit Geplantem“ gestrichelt in Sekundärfarbe zeigen, letzteres nur bei abweichenden Einträgen nach jetzt und dann mit Legende; dazu eine beschriftete Linie „Jetzt“. Werte unter 0,5 mg MUST auf der Nulllinie liegen. Die Kurve MUST für VoiceOver anpassbar sein (nächste/vorige Periode) und Lade- und Fehlerzustand je Seite zeigen.

#### Scenario: Geplante Einträge
- **GIVEN** heute 12:00 mit 100 mg um 08:00 und 100 mg um 16:00
- **WHEN** der Nutzer das Sheet öffnet
- **THEN** zeigt die Kurve ab 12:00 die Hauptlinie durchgezogen, „Mit Geplantem“ gestrichelt mit Sprung um 16:00 und die Legende

#### Scenario: Keine geplanten Einträge
- **GIVEN** heute ohne Einträge nach jetzt
- **WHEN** der Nutzer das Sheet öffnet
- **THEN** zeigt die Kurve weder gestrichelte Linie noch Legende

#### Scenario: VoiceOver auf anderer Periode
- **GIVEN** VoiceOver ist an und die Kurve zeigt nicht den gewählten Tag
- **WHEN** VoiceOver die Kurve erreicht
- **THEN** liest es „Koffeinverlauf“ mit Periode, Höchstwert, Endwert und Toleranz und bietet Anpassen für nächste/vorige Periode

#### Scenario: Lesefehler
- **GIVEN** ein Block lässt sich nicht lesen
- **WHEN** die Seite angezeigt wird
- **THEN** steht dort „Koffeinverlauf konnte nicht geladen werden.“ mit „Erneut versuchen“, das den Block erneut lädt
