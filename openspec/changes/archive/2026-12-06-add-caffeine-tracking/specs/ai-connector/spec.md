# ai-connector

## ADDED Requirements

### Requirement: Koffein über MCP

`get_nutrition_days` SHALL je Eintrag und Tag `caffeineMilligrams` liefern, wenn vorhanden. Das Lese-Tool `get_caffeine` (Datum, Standard heute) SHALL Tagessumme, Restmenge zur Schlafenszeit, Stundenwerte der Kurve, wirksame Einstellungen und den Schätzungshinweis liefern, berechnet wie in der App. `log_food` und `update_nutrition_entry` SHALL Koffein pro 100 g annehmen, `get_profile` und `set_profile` die drei Koffein-Einstellungen.

#### Scenario: Kurve über MCP
- **GIVEN** Nutzer A hat heute 150 mg Koffein um 15:00, Halbwertszeit 5 h, Schlafenszeit 01:00; Nutzer B hat 300 mg am selben Tag
- **WHEN** die verbundene App von Nutzer A `get_caffeine` aufruft
- **THEN** liefert das Tool Tagessumme 150 mg, zur Schlafenszeit 38 mg, um 20:00 75 mg und keine Werte von Nutzer B

#### Scenario: Einstellungen über MCP
- **WHEN** die verbundene App von Nutzer A `set_profile` mit `caffeineHalfLifeHours` 6 aufruft
- **THEN** rechnen `get_caffeine` und die App von Nutzer A mit 6 h
