## Why

Seit #419 schätzt der Server den beobachteten Gesamtumsatz, aber niemand nutzt ihn. Der Rechner bleibt bei der Formel, und wer seine Zielrate dauerhaft verfehlt, merkt es erst bei der nächsten Neuberechnung. #420 zeigt den Wert an, mischt ihn in Rechner und MCP gleich ein und schlägt nach zwei verfehlten Wochen eine konkrete Anpassung vor (Teil von #411).

## What Changes

- Reine Funktion `kcal-calc-v1` in C# und Dart um einen optionalen beobachteten Wert ergänzt: `effektiv = Formel · (1 − Gewicht) + beobachtet · Gewicht`, Ruhetag-Umsatz um denselben Betrag verschoben, Anpassung, Tagesziele und Makros vom effektiven Wert; `formulaResults` bleiben rein, `results.tdeeSource = "blended"`, `observed` hält Fenster, Wert, Gewicht und den verwendeten Formel- und Mischwert fest. Gemeinsame Fixture.
- App: Client für `GET /api/v1/insights/energy-expenditure`, nur online, je Tag im Speicher zwischengespeichert, bei Fehlern still ausgeblendet.
- Rechner-Karte: „Beobachtet“ mit Fenster oder dem Grund; mit Mischung „Gesamtumsatz“ (gemischt) und „Formel“. Körperziel: „Verbrauch (beobachtet)“ auf 10 kcal gerundet.
- Neuer Auslöser „Rate verfehlt Zielband“ (`rate_miss_hint.dart`) in derselben Hinweiszeile mit derselben Ruhezeit; „Anpassen“ legt eine neue berechnete Zielphase ab heute an, die Herleitung erhält `observedAdjustments` (höchstens vier, ältere zusammengefasst).
- MCP: `preview_nutrition_targets` und `apply_calculated_nutrition_targets` mischen wie die App und nennen den beobachteten Wert oder den Grund, warum er fehlt.

## Capabilities

### New Capabilities

### Modified Capabilities
- `nutrition-targets`: Mischung im Rechner, Anzeige, Auslöser „Rate verfehlt“ und Anpassung nach dem Verlauf.
- `ai-connector`: Vorschau und Übernahme berechneter Ziele mischen den beobachteten Wert.

## Impact

- App: `energy_calculator.dart`, `energy_derivation_record.dart`, neue `observed_expenditure.dart` und `rate_miss_hint.dart`, API-Modelle und Insights-Repository, Rechner-, Körper- und Essen-Ansicht.
- Backend: `EnergyCalculator`, `EnergyDerivationRecords`, `RecalculationHints` (Formelbasis), `CalculatedTargetPlanner`, MCP-Vorschau.
- Verträge: Fixtures `energy-calculator.json` und `energy-derivation-record.json` erweitert; keine API- oder Datenbankänderung. Gespeicherte Herleitungen ohne Mischung bleiben lesbar.
