## MODIFIED Requirements

### Requirement: Lebensmittel über MCP

Der MCP-Server SHALL die lesenden Tools `search_foods(query, page)`, `get_food_by_barcode(barcode)` und `list_recent_foods(limit)` anbieten. Suche und Barcode MUST den Lebensmittelkatalog der App mit Werten je 100 g und Portion nutzen und Fehler des Anbieters ohne Details melden. `list_recent_foods` MUST 1 bis 50 Lebensmittel wie „Zuletzt verwendet“ in der App liefern, je mit letzter Portion und Portionen je Mahlzeit.

#### Scenario: Zuletzt gegessen
- **GIVEN** Nutzer A hat gestern „Skyr“ erfasst, Nutzer B „Fremdprodukt“
- **WHEN** die verbundene App von Nutzer A `list_recent_foods` aufruft
- **THEN** enthält die Antwort „Skyr“ mit Werten je 100 g, letzter Portion und Portion je Mahlzeit und keine Einträge von Nutzer B

## ADDED Requirements

### Requirement: Zuletzt verwendet wie in der App

Der Server SHALL „Zuletzt verwendet“ nach der Regel der App bilden: Tag absteigend, dann Mahlzeit von Snacks bis Frühstück, dann Position absteigend. Einträge mit gleichem Name, Marke und Barcode MUST ohne Unterschied der Groß-/Kleinschreibung ein Lebensmittel sein, mit Werten des neuesten Eintrags. Er MUST `limit` verschiedene Lebensmittel liefern, wenn so viele vorhanden sind. App und Server MUST die gemeinsame Fixture `recent-foods.json` erfüllen.

#### Scenario: Reihenfolge innerhalb eines Tages
- **GIVEN** Nutzer A hat an einem Tag „Haferflocken“ zum Frühstück und „Skyr“ als Snack erfasst
- **WHEN** die verbundene App `list_recent_foods` aufruft
- **THEN** steht „Skyr“ vor „Haferflocken“, unabhängig von den Eintrags-IDs

#### Scenario: Entdopplung ohne Groß-/Kleinschreibung
- **GIVEN** Nutzer A hat „Skyr“ von „Arla“ und später „skyr“ von „arla“ mit anderen Nährwerten erfasst
- **WHEN** die verbundene App `list_recent_foods` aufruft
- **THEN** erscheint ein Lebensmittel „skyr“ mit den Nährwerten des neueren Eintrags

#### Scenario: Kein Unterfüllen
- **GIVEN** die acht neuesten Einträge von Nutzer A sind „Skyr“, davor steht „Apfel“
- **WHEN** die verbundene App `list_recent_foods` mit `limit` 2 aufruft
- **THEN** enthält die Antwort „Skyr“ und „Apfel“

#### Scenario: REST in derselben Reihenfolge
- **GIVEN** ein früherer Tag von Nutzer A wurde zuletzt geändert
- **WHEN** die App `GET /api/v1/nutrition/recent` aufruft
- **THEN** stehen die Lebensmittel des jüngeren Tages zuerst, in der Form der bisherigen Antwort

### Requirement: Standardmenge aus zuletzt verwendet

`log_food` mit `recentEntryId` ohne Menge SHALL die jüngste Portion des Lebensmittels in der Zielmahlzeit eintragen, sonst seine letzte Portion. War die Portion in Stück erfasst und ist ein Stückgewicht bekannt, MUST sie als Stückzahl × Stückgewicht des neuesten Eintrags gelten, sonst gelten die Gramm. `save_saved_meal` MUST für einen Bestandteil per `recentEntryId` ohne Menge die letzte Portion nehmen.

#### Scenario: Gewohnte Menge der Mahlzeit
- **GIVEN** Nutzer A hat „Skyr“ vor zwei Tagen mit 150 g zum Frühstück und gestern mit 250 g als Snack erfasst
- **WHEN** die verbundene App `log_food` mit der `recentEntryId` von „Skyr“ ohne Menge für das Frühstück aufruft
- **THEN** steht „Skyr“ mit 150 g im Frühstück
- **AND** ohne Menge zum Mittagessen mit 250 g

#### Scenario: Stück-Portion
- **GIVEN** Nutzer A hat „Ei“ zuletzt als 2 Stück à 60 g erfasst
- **WHEN** die verbundene App `log_food` mit der `recentEntryId` von „Ei“ ohne Menge aufruft
- **THEN** steht „Ei“ mit 2 Stück und 120 g im Tagebuch
