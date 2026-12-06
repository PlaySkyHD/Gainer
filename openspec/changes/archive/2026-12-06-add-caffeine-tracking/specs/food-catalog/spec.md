# food-catalog

## ADDED Requirements

### Requirement: Koffein aus Open Food Facts

Produkte aus Open Food Facts SHALL Koffein pro 100 g aus `caffeine_100g` mitbringen, umgerechnet von g in mg (× 1000). Negative Werte oder Werte über 100 g MUST leer bleiben. KI-Schätzung und Etiketten-Scan MUST Koffein leer lassen. Fehlendes Koffein MUST NOT die Übernahme verhindern.

#### Scenario: Barcode mit Koffein
- **GIVEN** ein Open-Food-Facts-Produkt mit `caffeine_100g` = 0,032
- **WHEN** der Nutzer den Barcode scannt
- **THEN** zeigt der Entwurf 32 mg Koffein pro 100 g

#### Scenario: Ungültiger Wert
- **GIVEN** ein Produkt mit `caffeine_100g` = −0,01 oder 150
- **WHEN** das Produkt gelesen wird
- **THEN** bleibt Koffein leer und das Produkt ist trotzdem übernehmbar

### Requirement: Koffein-Richtwerte für BLS-Getränke

Die App SHALL an einer Stelle Koffein-Richtwerte pro 100 g nach BfR/EFSA ausschließlich diesen BLS-Codes zuordnen: `N410100` 45 mg, `N411100` 133 mg, `N630000` 22,5 mg, `N610100` 15 mg, `N330000` und `N331000` 10,6 mg, `S570000` 50 mg, `S539900` 20 mg. Andere BLS-Einträge MUST ohne Koffein bleiben. Die Lizenzseite SHALL die Quelle nennen.

#### Scenario: Espresso
- **WHEN** der Nutzer „Espresso (Getränk)“ aus dem BLS übernimmt
- **THEN** trägt der Entwurf 133 mg Koffein pro 100 g

#### Scenario: Entkoffeiniert
- **WHEN** der Nutzer „Kaffee (Getränk) entkoffeiniert“ aus dem BLS übernimmt
- **THEN** trägt der Entwurf keinen Koffeinwert
