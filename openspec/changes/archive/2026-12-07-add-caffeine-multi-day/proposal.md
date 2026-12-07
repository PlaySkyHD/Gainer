# Proposal

## Why

Die Koffeinkurve zeigt nur den gewählten Tag von 00:00 bis zum Kurvenende und rechnet nur Tag und Vortag. Wann das Koffein eines späten Getränks am nächsten Tag wieder bei null ist, wann man nachlegt und wie viel Koffein über mehrere Tage im Körper bleibt, ist nicht sichtbar (#752, Rückmeldung nach v0.5.0). Zudem zählen spätere, schon geloggte Einträge heute bereits vor ihrer Uhrzeit nicht und künftige Tage kennen kein Restkoffein.

## What Changes

- Rechenregel (App und Server, Fixture `contracts/fixtures/caffeine-curve.json`): absolute Wanduhr-Minute über Kalendertage, **7-Tage-Fenster** statt nur Vortag; Hauptlinie **M** („Ohne weiteres Koffein“, nur Dosen bis jetzt), **P** („Mit Geplantem“, alle Dosen), **Tageslinie** (bis heute M, künftige Tage P); `visible` auch bei gerundetem Restkoffein > 0 mg um 00:00.
- App: Zeile, Sheet-Zahlen und Hinweise nutzen Tageslinie und 7-Tage-Fenster; die Kurve im Sheet wird wisch- und zoombar (Tag | Woche | Monat, Einrasten auf Perioden, Pinch), zeigt ab jetzt Hauptlinie und gestrichelt „Mit Geplantem“ mit Legende, „Jetzt“-Linie, lädt Tage blockweise nach und bietet VoiceOver-Anpassen-Aktion und reduzierte Bewegung.
- MCP: `get_caffeine` rechnet nach der neuen Regel (Form unverändert); neues Lese-Tool `get_caffeine_timeline` (`from`/`through`, max. 31 Tage) mit Stundenwerten M und `withPlannedMilligrams` sowie Tageswerten; Skill `fitness-data-principles` ergänzt.

Kein Breaking Change: `get_caffeine` behält Signatur und Form; nur Werte ändern sich nach der erweiterten Regel.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `meal-tracking`: Koffein-Abbaukurve (7-Tage-Fenster), neue Anforderung zu Hauptlinie/Geplantem/Tageslinie, Koffein im Ernährungstag (Sichtbarkeit durch Restkoffein, wischbare Kurve), neue Anforderungen zum mehrtägigen Verlauf.
- `ai-connector`: Koffein über MCP und Schlafhinweis rechnen mit jetzt und Tageslinie; neue Anforderung `get_caffeine_timeline`.

## Impact

- App: `lib/domain/models/nutrition/caffeine_curve.dart` (Timeline, Perioden), `lib/ui/features/nutrition/caffeine_curve_chart.dart`, `caffeine_sheet.dart`, neues Verlauf-ViewModel, `nutrition_view_model.dart`, `NutritionRepository` (Bereichsgrenzen); Tests unter `test/domain/nutrition`, `test/ui/nutrition`, `test/data/nutrition`.
- Server: `src/Gainer.Core/Nutrition/CaffeineCurve.cs`, `src/Gainer.Api/Mcp/GainerCaffeineTools.cs`, Skill `fitness-data-principles`; Tests `CaffeineCurveFixtureTests`, `ConnectorFlowTests.Caffeine.cs`, Tool-Liste in `ConnectorFlowTests`.
- Keine Migration, keine neue Datenkategorie, keine Sync-Änderung.
