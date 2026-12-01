## 1. Rechner

- [x] 1.1 `customRatePercent` mit Grenzen und `rateAboveLimit` in C# und Dart, neue Fixture-Fälle, bestehende Fälle unverändert
- [x] 1.2 Herkunft `previousTarget` in Herleitung (C#, Dart, Fixture)
- [x] 1.3 Körperziel-Schlüssel ohne ID, Startgewicht und Startdatum (C#, Dart, Fixture, roter Lauf vor dem Fix)
- [x] 1.4 Neuberechnung übernimmt `customRatePercent` (Fixture-Fall)

## 2. MCP

- [x] 2.1 `ratePercent`, `bodyFatPercent`, `scenarios`, `pace`, `goalProjection`, `leanMass`; alle fehlenden Eingaben in einem Fehler
- [x] 2.2 `list_check_ins` mit Tagesaktivität, `source` in den Cardio-Tools
- [x] 2.3 Server-Anweisungen und Skills `fitness-data-principles`, `nutrition-energy-macros`

## 3. Backend

- [x] 3.1 Sync-Ressource `DailyActivityDay`, Protokoll 10, Migration
- [x] 3.2 `source`/`sourceName` an Cardio-Einheiten, Strava-Ausschluss
- [x] 3.3 Schritte aus `DailyActivityDay` im Aktivitätsvorschlag

## 4. App

- [x] 4.1 Pigeon-API `health_activity_api` und `NativeHealthActivity.swift`
- [x] 4.2 Import bei Start und Rückkehr, Freigabe nur nach Nutzeraktion
- [x] 4.3 Workout-Zuordnung, Überspringen eigener, bekannter, gelöschter und überlappender Workouts
- [x] 4.4 Herleitung zeigt eigenes Tempo und Herkunft „Aus dem bisherigen Ziel“

## 5. Prüfen

- [x] 5.1 Unit-, Integrations- und App-Tests der betroffenen Bereiche
- [x] 5.2 `openspec validate --specs --strict` nach dem Archivieren
