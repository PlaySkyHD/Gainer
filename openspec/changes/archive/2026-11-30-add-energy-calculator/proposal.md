# Proposal

## Why

Zielphasen entstehen bisher nur von Hand. Für berechnete Ziele (#410) braucht es zuerst einen Bedarfsrechner, dessen Zahlen nachvollziehbar sind und in App und Backend übereinstimmen.

## What Changes

- Neue reine, versionierte Funktion `kcal-calc-v1` in C# (`EnergyCalculator`) und Dart (`energy_calculator.dart`): Grundumsatz, Gesamtumsatz, Zielanpassung, Ziele für Trainings- und Ruhetag, Makros, Warnungen und eine strukturierte Herleitung samt deutscher Kurzbegründung.
- Gemeinsame Fixture `contracts/fixtures/energy-calculator.json`, die beide Seiten prüfen.

## Capabilities

### Modified Capabilities

- `nutrition-targets`: neue Anforderung „Bedarfsrechner kcal-calc-v1“.

## Impact

Nur die Rechnung. Keine Oberfläche, keine Persistenz, kein Sync, keine API und keine neue nutzersichtbare Funktion; die MCP-Tools folgen mit #417. Die Anforderung „Nutzerisolation und keine automatischen Zielwerte“ gilt unverändert, weil die Funktion nichts anlegt, vorschlägt oder speichert.
