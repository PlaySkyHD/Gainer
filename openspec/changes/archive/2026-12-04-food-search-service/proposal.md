# Proposal

## Why

`search_foods` über MCP und die Produktsuche der App scheiterten am 2026-12-04 meist mit „The food catalog is not reachable right now“. Das Produktionslog zeigt für jeden Fehlschlag ein `503` von Open Food Facts; der Barcode-Abruf (`/api/v3/product`) lief zur selben Zeit mit `200`. Die alte Suche `cgi/search.pl` liefert anonymen Clients auch bei einer Anfrage pro Minute eine HTML-Drosselseite („temporarily unavailable … not available to anonymous users“) und findet selbst bei `200` naheliegende Treffer nicht („Erbsen Möhren Dose“ → `count: 0`, der Suchdienst findet 6 Produkte). Jeder Fehler wurde zudem als „not reachable“ gemeldet, auch das eigene Suchbudget.

Beim Barcode-Abruf fiel außerdem Produkt 4311501720585 auf: 634 kcal neben 1.376 kJ (= 329 kcal), ohne Qualitätshinweis.

## What Changes

- Die Produktsuche nutzt den Suchdienst von Open Food Facts (`https://search.openfoodfacts.org/search`, Sprachen `de,en`) statt `cgi/search.pl`; Adresse konfigurierbar über `OpenFoodFacts:SearchBaseUrl`. Gleicher Anbieter und Datenbestand, keine neue Infrastruktur.
- Der Suchtext wird vor dem Senden auf Wörter reduziert (Klammern, Anführungszeichen, `feld:wert`, `+`/`-`, Platzhalter, `&&`/`||` entfallen; `AND`/`OR`/`NOT` werden kleingeschrieben), weil der Dienst Lucene-Syntax mit `400` ablehnt. Bleibt kein Wort, gibt es eine leere Trefferliste ohne Anfrage.
- Marken aus dem Suchdienst kommen als Liste mit Sprachpräfix (`xx:`) und werden ohne Präfix zusammengefügt.
- `search_foods` nennt die Fehlerursache (eigenes Suchbudget, Suche vorübergehend nicht verfügbar, Zeitüberschreitung, unbrauchbare Antwort, nicht verarbeitbarer Suchtext), weiter ohne Details des Anbieters. Fehlermeldungen von `get_food_by_barcode` bleiben unverändert.
- Die Tool-Beschreibung von `search_foods` erklärt, dass gemischte Namens- und Markenwörter oft nichts finden.
- Neuer Qualitätshinweis `energy_units_mismatch`, wenn kcal und kJ eines Produkts um mehr als 10 % und mehr als 10 kcal auseinanderliegen. Der kcal-Wert bleibt unverändert.

Non-Goals: kein anderer Datenanbieter, kein zusätzlicher Cache-Dienst, kein Rückfall auf `cgi/search.pl`, keine zweite Suchanfrage je Suche, keine Anzeige von Qualitätshinweisen in der App.

Security: Suchtexte stehen weiter in keinem Log. Fehlermeldungen enthalten weder Statuscodes noch Antwortinhalte des Anbieters.

Breaking Changes: keine. Bekannte Einschränkung: Der Suchdienst liefert Marken teils als Slug (`king-s-crown`), der Barcode-Abruf weiterhin als Anzeigename.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `food-catalog`: Produktsuche über den Suchdienst mit bereinigtem Suchtext; Hinweis auf widersprüchliche Energieangaben.
- `ai-connector`: `search_foods` nennt die Fehlerursache.

## Impact

- Betroffen: `src/Gainer.Infrastructure/Catalog/OpenFoodFactsCatalog.cs`, `OpenFoodFactsOptions.cs`, `src/Gainer.Api/Mcp/GainerFoodTools.cs`, Tests in `OpenFoodFactsCatalogTests` und `GainerFoodToolsTests`.
- Nicht betroffen: Datenmodell, Migrationen, Sync, HTTP-Verträge (OpenAPI), App-Code, Deployment-Konfiguration.
