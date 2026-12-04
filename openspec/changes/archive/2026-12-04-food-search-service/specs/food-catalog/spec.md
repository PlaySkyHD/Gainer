# Spec Delta

## ADDED Requirements

### Requirement: Produktsuche über den Suchdienst

Die Produktsuche SHALL den Suchdienst von Open Food Facts (`search.openfoodfacts.org`) mit den Sprachen Deutsch und Englisch nutzen, nicht `cgi/search.pl`. Der Adapter MUST den Suchtext vor dem Senden auf Wörter reduzieren, sodass er keine Suchsyntax (Klammern, Anführungszeichen, Feldnamen, Operatoren, Platzhalter) enthält. Bleibt kein Wort übrig, MUST er eine leere Trefferliste ohne externe Anfrage liefern.

#### Scenario: Suche mit Sonderzeichen

- **GIVEN** der Nutzer sucht „Hähnchenbrust-Streifen (gegart)“
- **WHEN** das Backend die Suche ausführt
- **THEN** fragt es den Suchdienst mit „Hähnchenbrust Streifen gegart“ ab und liefert dessen Treffer
- **AND** ein Suchtext nur aus Zeichen wie „&& ()“ liefert keine Treffer und keine externe Anfrage

#### Scenario: Marken aus dem Suchdienst

- **GIVEN** ein Treffer nennt die Marken `xx:Gut & Günstig` und `xx:edeka`
- **WHEN** der Adapter ihn normalisiert
- **THEN** lautet die Marke „Gut & Günstig, edeka“

### Requirement: Widersprüchliche Energieangaben kennzeichnen

Nennt ein Produkt Kilokalorien und Kilojoule und weicht der kcal-Wert um mehr als 10 % und mehr als 10 kcal von kJ / 4,184 ab, MUST der Adapter den Qualitätshinweis `energy_units_mismatch` setzen. Der kcal-Wert des Produkts MUST unverändert bleiben.

#### Scenario: kcal widerspricht kJ

- **GIVEN** ein Produkt nennt 634 kcal und 1.376 kJ je 100 g (1.376 / 4,184 ≈ 329 kcal)
- **WHEN** der Adapter es normalisiert
- **THEN** behält es 634 kcal und trägt den Hinweis `energy_units_mismatch`
- **AND** ein Produkt mit 329 kcal und 1.376 kJ oder mit 3 kcal und 17 kJ trägt den Hinweis nicht
