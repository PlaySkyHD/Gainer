## Why

In einer Coaching-Sitzung über MCP (Diät, 22 Jahre, 181 cm, 81,5 kg, 23 % Körperfett) stieß Claude auf Lücken: nur drei feste Tempi, kein Körperfett als Eingabe, fehlende Angaben einzeln je Aufruf, keine Wiederverwendung früherer Eingaben, kein Szenarienvergleich, ein BodyGoal-Hinweis nach unverändert neu angelegtem Ziel, keine Cardio-Einheiten aus der Uhr und keine Schritttage ohne gewogenen Check-in.

## What Changes

- `kcal-calc-v1` nimmt statt `rate` auch `customRatePercent` (ganze % des Gesamtumsatzes; abnehmen 1–40, zunehmen 1–15). Ein eigenes Tempo zum Abnehmen über 1 % Körpergewicht je Woche lehnt der Rechner mit `rateAboveLimit` und dem höchsten passenden Wert ab. Die festen Stufen rechnen unverändert. C# und Dart, gemeinsame Fixtures.
- Herkunft `previousTarget` für Alltags- und PAL-Stufe aus dem aktuellen berechneten Ziel, wenn es keinen Vorschlag gibt.
- Körperziel-Auslöser der Neuberechnung vergleicht nur Art, Zielgewicht und Zieldatum; ein gleich neu angelegtes Ziel löst keinen Hinweis aus.
- MCP: `ratePercent`, `bodyFatPercent`, `scenarios`; Vorschau mit `pace`, `goalProjection` (Wochen als Spanne aus ±10 % Unsicherheit des Gesamtumsatzes) und `leanMass`; alle fehlenden Eingaben in einem Fehler.
- Neue Sync-Ressource `DailyActivityDay` (Protokoll 10): Schritte und aktive Energie je Tag aus Apple Health, auch ohne Gewicht. `list_check_ins` liefert sie; der Aktivitätsvorschlag nutzt die Schritte, aktive Energie fließt in keine Rechnung.
- Workouts aus Apple Health werden automatisch Cardio-Einheiten mit `source` `healthKit`; eigene Gainer-Exporte, bekannte, gelöschte und überlappende Workouts werden übersprungen. Strava und der Apple-Health-Export nehmen importierte Einheiten nie mit.
- Der Lesezugriff für den Import wird nur nach einer Nutzeraktion angefragt („Mehr → Apple Health“); danach läuft der Import bei Start und Rückkehr in die App.

## Capabilities

### Modified Capabilities

- `nutrition-targets`: eigenes Tempo und Verlustgrenze, Herkunft `previousTarget`, Körperziel-Auslöser.
- `ai-connector`: Vorschau mit neuen Argumenten, Szenarien und Zieldauer; Tagesaktivität in `list_check_ins`; Quelle in den Cardio-Tools.
- `body-tracking`: Tagesaktivität aus Apple Health, Berechtigung für den Import.
- `cardio`: Workouts aus Apple Health übernehmen.
- `strava-export`: importierte Einheiten nicht exportieren.
- `offline-sync`: `DailyActivityDay` verlangt Protokoll 10.

## Impact

Core (Rechner, Herleitung, Neuberechnung, `EnergyPaces`, `DailyActivity`), Infrastructure (Migration `AddDailyActivityAndCardioSource`, Handler, Queries, Strava), MCP (Rechner-, Körper- und Cardio-Tools, Server-Anweisungen, Skills), App (Rechner-Domäne, Herleitungsansicht, neue Pigeon-API `health_activity_api`, `NativeHealthActivity.swift`, Import, Sync Protokoll 10), Fixtures. Server vor der App ausliefern.
