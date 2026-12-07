## MODIFIED Requirements

### Requirement: Koffein über MCP

`get_nutrition_days` SHALL je Eintrag und Tag `caffeineMilligrams` liefern, wenn vorhanden. Das Lese-Tool `get_caffeine` (Datum, Standard heute) SHALL Tagessumme, Restmenge zur Schlafenszeit, Stundenwerte der Kurve, wirksame Einstellungen und den Schätzungshinweis liefern, berechnet wie in der App mit 7-Tage-Fenster und Tageslinie. `log_food` und `update_nutrition_entry` SHALL Koffein pro 100 g annehmen, `get_profile` und `set_profile` die drei Koffein-Einstellungen.

#### Scenario: Kurve über MCP
- **GIVEN** heute nach 15:00; Nutzer A hat heute 150 mg Koffein um 15:00, Halbwertszeit 5 h, Schlafenszeit 01:00; Nutzer B hat 300 mg am selben Tag
- **WHEN** die verbundene App von Nutzer A `get_caffeine` aufruft
- **THEN** liefert das Tool Tagessumme 150 mg, zur Schlafenszeit 38 mg, um 20:00 75 mg und keine Werte von Nutzer B

#### Scenario: Einstellungen über MCP
- **WHEN** die verbundene App von Nutzer A `set_profile` mit `caffeineHalfLifeHours` 6 aufruft
- **THEN** rechnen `get_caffeine` und die App von Nutzer A mit 6 h

#### Scenario: Später geloggter Eintrag zählt heute erst ab seiner Uhrzeit
- **GIVEN** Server-Uhr heute 12:00, geloggt 100 mg um 08:00 und 100 mg um 16:00, Halbwertszeit 5 h, Schlafenszeit 23:00, Toleranz 30 mg
- **WHEN** die verbundene App `get_caffeine` aufruft
- **THEN** liefert das Tool `bedtimeMilligrams` 13 und `exceedsToleranceAtBedtime` false, und die Stundenwerte nach 12:00 gelten ohne weiteres Koffein

### Requirement: Koffein-Schlafhinweis über MCP

`get_caffeine` SHALL in den Hinweisen `exceedsToleranceAtBedtime` liefern: true genau dann, wenn die gerundete Restmenge zur Schlafenszeit über der Toleranz liegt, wie in der App. Die Tool-Beschreibung SHALL die Studienwerte zur Schlafwirkung als Durchschnitt mit Quelle (Gardiner et al. 2023) nennen und persönliche Minutenangaben zum Schlaf untersagen.

#### Scenario: Über der Toleranz nur für den eigenen Tag
- **GIVEN** heute nach 15:00; Nutzer A hat heute 150 mg Koffein um 15:00, Halbwertszeit 5 h, Schlafenszeit 01:00, Toleranz 30 mg; Nutzer B hat 300 mg am selben Tag
- **WHEN** die verbundene App von Nutzer A `get_caffeine` aufruft
- **THEN** liefert das Tool zur Schlafenszeit 38 mg und `exceedsToleranceAtBedtime` true, ohne Werte von Nutzer B

#### Scenario: Gleichstand
- **GIVEN** die gerundete Restmenge zur Schlafenszeit ist gleich der Toleranz
- **WHEN** `get_caffeine` aufgerufen wird
- **THEN** ist `exceedsToleranceAtBedtime` false

## ADDED Requirements

### Requirement: Koffeinverlauf über MCP

Der MCP-Server SHALL das Lese-Tool `get_caffeine_timeline` mit `from`/`through` (Standard: letzte 7 Tage bis heute, höchstens 31 Tage, `through` auch künftig) anbieten. Es MUST je volle Stunde die Hauptlinie und nach jetzt bei geplanten Einträgen `withPlannedMilligrams` liefern, dazu je Tag Tagessumme, Restmenge zur Schlafenszeit und Hinweise sowie Einstellungen und Schätzungshinweis, nur aus Daten des angemeldeten Nutzers.

#### Scenario: Zeitraum
- **GIVEN** Server-Uhr heute 12:00; Nutzer A hat heute 100 mg um 08:00 und 100 mg um 16:00, Nutzer B eigenes Koffein
- **WHEN** die verbundene App von Nutzer A `get_caffeine_timeline` für gestern bis heute aufruft
- **THEN** liefert es 48 Stundenwerte, `withPlannedMilligrams` nur für Stunden nach 12:00, je Tag Tageswerte und keine Werte von Nutzer B

#### Scenario: Ungültiger Zeitraum
- **WHEN** die verbundene App `get_caffeine_timeline` mit mehr als 31 Tagen oder `from` nach `through` aufruft
- **THEN** antwortet das Tool mit einem Fehler
