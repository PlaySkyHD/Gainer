## Why

Die wischbare Koffeinkurve (#752) zeigt den Verlauf über mehrere Tage, aber keine zusammenfassenden Kennzahlen. Nutzer möchten sehen, wie viel Koffein sie typischerweise im Körper haben und wie ihr Muster aussieht (#753).

## What Changes

- Neue Berechnung „Koffein-Kennzahlen“ in App (Dart) und Server (C#) auf Basis der Rechenregel aus #752, geprüft mit der neuen Fixture `contracts/fixtures/caffeine-metrics.json`: Ø Koffeinspiegel, Nächte über Toleranz, Tage nie bei 0 mg, Ø Tagessumme – nur aus geloggten Einträgen bis jetzt, ab 00:00 des frühesten Koffein-Tags.
- Koffein-Sheet: Gruppe „Kennzahlen“ mit Periodentitel unter der Kurve, nur in Woche und Monat, für die eingerastete Periode bis jetzt; Fußnote ohne medizinische Bewertung, VoiceOver schreibt „Ø“ aus.
- MCP: `get_caffeine_timeline` erhält `summary` mit denselben Kennzahlen für den gewählten Zeitraum (null, wenn der Zeitraum vor dem ersten Koffein-Tag oder in der Zukunft liegt); neue nutzerbezogene Abfrage des frühesten Koffein-Tags.
- MCP-Skill `fitness-data-principles`: Fragezeile und Regel für die Kennzahlen.

## Capabilities

### New Capabilities

### Modified Capabilities

- `meal-tracking`: neue Anforderung „Koffein-Kennzahlen“.
- `ai-connector`: neue Anforderung „Koffein-Kennzahlen über MCP“ (Feld `summary` von `get_caffeine_timeline`).

## Impact

- App: `lib/domain/models/nutrition/caffeine_metrics.dart`, `CaffeineHistoryViewModel`, `caffeine_sheet.dart`, Tests und Goldens unter `test/ui/nutrition`.
- Server: `Gainer.Core/Nutrition/CaffeineMetrics.cs`, `INutritionQueries` (frühester Koffein-Tag), `GainerCaffeineTools`, Unit- und Integrationstests.
- Keine neue Datenkategorie, kein neuer Empfänger, keine Speicherung, kein Sync.
