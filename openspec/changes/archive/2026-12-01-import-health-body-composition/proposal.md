## Why

Körperfettwaagen (z. B. RENPHO) schreiben Körperfett und fettfreie Masse nach Apple Health. Seit #409 (`add-check-in-body-composition`) kennt der Check-in beide Werte, füllt sie aber nur im Formular aus Apple Health vor. Wer die Waage nutzt, ohne den Check-in zu öffnen, verliert die Werte; Übersicht, `get_overview` und Bedarfsrechner nutzen sie nicht.

## What Changes

- Automatischer Abgleich (`HealthBodyCompositionSync`) über die Pigeon-Methoden aus #409: beim Laden von Kalender und Körper-Tab und bei der Rückkehr in die App für die letzten 90 Tage, nach dem Speichern eines Check-ins für dessen Tag. Je Tag gilt die jüngste Messung, gerundet auf zwei Stellen. Werte landen nur in vorhandenen Check-ins. Leere Felder werden gefüllt; ein gespeicherter Wert wird nur ersetzt, wenn er selbst eine Health-Messung des Tages ist, Eingaben bleiben. Der Abgleich fragt nie nach Berechtigungen und hält das Laden des Körper-Tabs nicht auf.
- Gewichtskarte: letzter Wert und Veränderung im Zeitraum für Körperfett und fettfreie Masse; heute stehen beide wie das Gewicht in der Karte statt im Check-in des Kalenders.
- Server: Dashboard und `get_overview` liefern die Körperzusammensetzung des Zeitraums (`bodyComposition`, optional; fehlende Werte `null`, die Reihe nur mit Messtagen).
- Bedarfsrechner der App: Körperfett aus dem neuesten Check-in der letzten 90 Tage ist vorbelegt (Herkunft `checkIn`), mit derselben Regel wie `preview_nutrition_targets` seit #465. Körperfett ändert das Ergebnis nicht, es ergänzt die Vergleichsformel Katch-McArdle.
- Nicht übernommen: BMI (aus Gewicht und Größe ableitbar), viszerales Fett, Muskel- und Skelettmuskelmasse, Körperwasser, Knochenmasse, Protein und metabolisches Alter (kein HealthKit-Typ).

## Capabilities

### Modified Capabilities

- `body-tracking`: automatischer Abgleich, Ausnahme bei den Health-Berechtigungen.
- `overview`: Körperzusammensetzung in der Gewichtskarte und im Check-in des Tages.
- `ai-connector`: Körperzusammensetzung in `get_overview`.
- `nutrition-targets`: Körperfett aus dem Check-in im Rechner und in der Herleitung.

## Impact

App (`CheckInHealthCoordinator.readBodyComposition`, `HealthBodyCompositionSync`, `BodyRepository.updateBodyComposition`, Körper-Tab, Kalender, Übersicht, Bedarfsrechner), Core/Infrastructure (Dashboard), API-Vertrag (optionales Feld `bodyComposition`), MCP, Keine Migration und kein neuer Pigeon-Kanal: Spalten, Health-Typen und Berechtigungen kommen aus #409.
