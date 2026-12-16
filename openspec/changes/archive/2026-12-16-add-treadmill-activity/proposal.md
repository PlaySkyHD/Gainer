# Proposal

## Why

Wer auf dem Laufband läuft oder geht, wählt heute „Laufen“ oder „Gehen“ und schaltet „Strecke aufzeichnen“ aus; Gainer merkt sich den Schalter je Sportart, Apple Health sieht keinen Indoor-Lauf, und die Steigung des Laufbands fließt nirgends ein (Issue #937).

## What Changes

- Neue Sportart `Treadmill` „Laufband“: Indoor, ohne Leistung, ohne GPS, Symbol `CupertinoIcons.arrow_right_arrow_left_square`. Erscheint überall, wo Sportarten gewählt oder angezeigt werden (Start-Sheet, Statistik-Filter, Cardio-Blöcke, Tagebuch, Kalender, Detail, Live, Teilen-Seite, Energierechner).
- Neues optionales Feld `inclinePercent` (Ø-Steigung, 0–30 %, eine Nachkommastelle) nur bei `Treadmill`; Eingabe im Sheet „Werte“, Anzeige im Detail. Server: Spalte `InclinePercent numeric(3,1)` mit Check-Constraint, Migration `AddTreadmillActivityType`.
- Energie: `speed` nach ACSM mit Steigung (Gehen 0,1·v + 1,8·v·G + 3,5, Laufen 0,2·v + 0,9·v·G + 3,5) auch für `Treadmill`; MET-Rückfall `Treadmill` 3,8 / 4,8 / 8,5. Server und App gleich über die Fixtures.
- Apple Health: Export als Indoor-Lauf; neue Indoor-Läufe und -Gänge aus Health werden `Treadmill`. Uhr startet `.running` indoor.
- Strava: `sport_type` `Run`, TCX `Running`, `trainer` true.
- MCP: `log_cardio_session`, `update_cardio_session` nehmen `inclinePercent` an, Lese-Tools liefern es; Beschreibungen nennen „Treadmill (Laufband)“.
- **BREAKING (Sync):** Protokoll 20. `CardioSession`, `TrainingPlan` und `Workout` verlangen 20, weil ältere Apps bei `Treadmill` scheitern bzw. `inclinePercent` beim Speichern verlieren würden.
- Datenschutzseite: „aus Leistung, Puls, Tempo und Steigung bzw. Dauer und Körpergewicht“.

## Non-Goals

Steigung bei anderen Sportarten, auf der Teilen-Seite, in Health oder Strava; Umstellen bereits importierter Einheiten; Sportart in Intervall-Vorlagen; Bestzeiten für das Laufband; Steigung in Live-Ansicht und Uhr.

## Security

Keine neuen Endpunkte, Empfänger oder Datentypen. Die Steigung ist ein Cardio-Wert wie die Distanz und bleibt nutzergebunden (UserId aus der Sitzung). Privacy Manifeste unverändert.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `cardio`: Liste der Sportarten; neue Anforderungen zur Steigung, zur Energie auf dem Laufband und zu Apple Health.
- `nutrition-targets`: MET-Tabelle um `Treadmill`.
- `strava-export`: Sportart beim Export um Laufband.
- `offline-sync`: Laufband in Protokoll 20.
- `ai-connector`: Steigung in den Cardio-Tools.

## Impact

Backend: `CardioActivityTypes`, `CardioSession`, `CardioSessionValidation`, `CardioSessionMutations`/Handler/Queries, `AppDbContext`, Migration, `UnitEnergy`, `EnergyActivityKinds`, `ActivitySuggestions`, `StravaActivityContent`, `SyncResourceProtocol`, `SyncContracts`, MCP-Cardio-Tools, `TrainingWriteSupport`, `CalculatedTargetPlanner`, OpenAPI. App: `cardio_session.dart`, `cardio_format.dart`, Start-Sheet, Detail mit Sheet „Werte“, `unit_energy.dart`, `energy_calculator.dart`, `activity_suggestions.dart`, Labels, `health_workout_import.dart`, `sync_payload_codec.dart`, `sync_protocol.dart`. Swift: `NativeHealthKit.swift`, `NativeWatchConnectivity.swift`, `CardioTests.swift`. Fixtures `unit-energy.json`, `energy-calculator.json`, `activity-suggestions.json`. `deploy/Caddyfile`. Phase: private Kernjourney.
