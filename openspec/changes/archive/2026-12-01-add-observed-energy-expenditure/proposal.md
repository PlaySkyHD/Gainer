## Why

Der Bedarfsrechner schätzt den Gesamtumsatz nur aus Formeln. Wer regelmäßig isst und wiegt, liefert genug Daten, um den tatsächlichen Umsatz zu beobachten: Zufuhr minus Energie der Gewichtsänderung. #420 braucht diesen Wert, um eine Neuberechnung mit beobachtetem Umsatz vorzuschlagen; Assistenten sollen die Frage „Wie viel verbrauche ich wirklich?“ beantworten können (Teil von #411, Issue #419).

## What Changes

- Neue reine Funktion `EnergyExpenditure` (Algorithmus `tdee-observed-v1`) mit der Tagesregel `nutrition-complete-day-v1`: vollständige Ernährungstage, OLS-Gewichtstrend, Energiedichte 7.700/5.500 kcal/kg, beobachteter Umsatz und Mischung mit dem Formelwert. Gerundet wird erst bei der Ausgabe.
- Formelbasis: `results.formulaTdeeKcal` der geltenden berechneten Zielphase, ältere Herleitungen nur ohne Mischung, sonst Neuberechnung aus den gespeicherten Eingaben; ohne berechnete Phase rechnet der Server mit `kcal-calc-v1`, persönlichen Daten, neuestem Gewicht und Aktivitätsvorschlägen.
- Neuer Endpunkt `GET /api/v1/insights/energy-expenditure?through=YYYY-MM-DD` mit dem Ergebnis für das 28-Tage-Fenster und unabhängig für das 7 Tage frühere Fenster.
- Neues lesendes MCP-Tool `get_energy_expenditure` mit demselben Inhalt, Eintrag im Skill `fitness-data-principles`.
- Gemeinsame Fixture `contracts/fixtures/observed-tdee.json`. Keine UI, keine Datenbankänderung.

## Capabilities

### New Capabilities

### Modified Capabilities
- `nutrition-targets`: vollständige Ernährungstage und beobachteter Gesamtumsatz.
- `ai-connector`: lesende Tools um den beobachteten Gesamtumsatz ergänzt.

## Impact

- Backend: `Gainer.Core/Insights/EnergyExpenditure.cs`, `InsightQueries`, `InsightsController`, `InsightContracts`, `GainerNutritionTools`, MCP-Skill.
- Vertrag: neuer optionaler Endpunkt in `contracts/openapi/Gainer.Api.json`, keine Änderung bestehender Felder.
- Tests: Fixture-, Abfrage-, Controller- und Connector-Tests mit zwei Nutzern.
