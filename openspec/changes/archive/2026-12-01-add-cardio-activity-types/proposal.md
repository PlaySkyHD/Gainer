# Proposal

## Why

Der Zonentrainer kennt nur das Rad-Ergometer. Cardio-Einheiten auf Laufband, Rudergerät, Crosstrainer, Ski-Ergometer oder Stepper lassen sich weder starten noch richtig nach Health exportieren (Teil von #407, Issue #421). Die Sportart ist bereits Teil des Sync-Vertrags (`activityType`), hat aber nur den Wert `IndoorCycling`.

## What Changes

- Neue Sportarten mit festen Wire-Namen: `Running`, `Walking`, `Rowing`, `Elliptical`, `SkiErgometer`, `StairStepper` neben `IndoorCycling`. Jede Art hat Label, Symbol, „Leistung“ (Ø-Leistung erlaubt) und „Indoor“.
- Server: Check-Constraint per Migration `AddCardioActivityTypes` erweitert; Validierung lehnt Ø-Leistung bei Arten ohne Leistung ab.
- **BREAKING (Sync):** Protokoll 9. `CardioSession` verlangt Protokoll 9, weil alte Apps bei unbekannter Sportart scheitern. Pull und Registrierung älterer Apps eines Kontos mit Cardio-Einheiten antworten mit `upgrade_required`.
- App: Start-Sheet mit Zeile „Gerät“, vorbelegt mit der zuletzt genutzten Sportart (lokal in den Cardio-Einstellungen); das Angebot nach dem Krafttraining nutzt sie ebenfalls. Liste, Detail, Live-Screen, Live Activity und Kalender zeigen Label und Symbol. Das Feld „Ø Leistung“ nur bei Arten mit Leistung. Cardio-Statistik mit Filter nach Sportart (Standard: zuletzt genutzte), „Aerobe Form“ nur bei Arten mit Leistung.
- HealthKit-Export: Workout-Typ je Sportart, `HKMetadataKeyIndoorWorkout` nur bei Indoor-Arten.
- Strava (geparkt): Name, `sport_type` und `trainer` je Sportart.
- MCP: Cardio-Lesetools geben zusätzlich `activityLabel` aus.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `cardio`: neue Anforderung „Sportarten im Zonentrainer“; Start, Tagebuch/Detail, Live Activity, Health-Export, Aerobe Form und Angebot nach dem Krafttraining angepasst.
- `offline-sync`: „Neue Ressourcen nur für Apps, die sie kennen“ – Cardio verlangt Protokoll 9.
- `ai-connector`: neue Anforderung zur Sportart in den Cardio-Tools.
- `strava-export`: neue Anforderung zur Sportart beim Export.

## Impact

Backend: `CardioActivityTypes`, `CardioSessionValidation`, `AppDbContext`, Migration, `SyncResourceProtocol`, `SyncContracts`, `StravaActivityContent`, `GainerCardioTools`. App: `cardio_session.dart`, `cardio_preferences.dart`, Start-Sheet, Live, Detail, Statistik, Tagebuch, Kalender, `sync_protocol.dart`. Swift: `NativeHealthKit.swift`. Keine neue Sync-Ressource; der Vertrag bleibt rückwärtskompatibel für Rad-Ergometer-Einheiten.
