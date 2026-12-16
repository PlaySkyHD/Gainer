# Tasks

## 1. Server

- [ ] 1.1 `CardioActivityTypes.Treadmill` (Label, Indoor, ohne Leistung/GPS), Feld `InclinePercent` in Entity, Mutationswerten, Validierung (0–30, eine Nachkommastelle, nur Laufband), Handler, Queries und Sync-Snapshot. Prüfung: `CardioSessionTests`, Validierungs-Unit-Tests.
- [ ] 1.2 `AppDbContext`-Constraints und Migration `AddTreadmillActivityType`, `dotnet format`. Prüfung: Integrationstest Speichern mit Steigung, Ablehnung bei anderer Sportart.
- [ ] 1.3 `UnitEnergy` mit Steigung und `Treadmill`, MET `Treadmill` in `EnergyActivityKinds`, `ActivitySuggestions` („Laufband-Einheit“, „Laufband-Einheiten“); Fixtures `unit-energy.json`, `energy-calculator.json`, `activity-suggestions.json` ergänzen. Prüfung: Fixture-Tests Server.
- [ ] 1.4 Strava: `Treadmill` → TCX „Running“, `sport_type` „Run“, Trainer. Prüfung: `StravaActivityContentTests`.
- [ ] 1.5 Protokoll 20: `SyncResourceProtocol`, `SyncContracts`, Mindestversion `CardioSession`, `TrainingPlan`, `Workout`. Prüfung: `SyncContractTests`, Upgrade-Gate-Integrationstest.
- [ ] 1.6 MCP: `inclinePercent` in `log_cardio_session`, `update_cardio_session` (inkl. `clear`), Lese-Records; Beschreibungen „Treadmill (Laufband)“ in Cardio-Tools, `TrainingWriteSupport`, `CalculatedTargetPlanner`; OpenAPI neu erzeugt. Prüfung: `ConnectorFlowTests` (zwei Nutzer).

## 2. App

- [ ] 2.1 `CardioActivityType.treadmill`, Symbol, `nativeSyncProtocolVersion = 20`, Feld `inclinePercent` in Domäne, Repository und Sync-Codec. Prüfung: Domänen- und Codec-Tests.
- [ ] 2.2 Energie (`unit_energy.dart` mit Steigung), `energy_calculator.dart`, `activity_suggestions.dart`, Labels im Energierechner. Prüfung: Fixture-Tests App.
- [ ] 2.3 Start-Sheet (Fußnote, kein Schalter bei Laufband), Sheet „Werte“ mit „Ø-Steigung“, Detailanzeige. Prüfung: Widget-Tests inkl. Textgröße 2.
- [ ] 2.4 Health-Import: Indoor-Lauf/-Gang → `treadmill`. Prüfung: `health_activity_importer_test.dart`.

## 3. iOS

- [ ] 3.1 `NativeHealthKit.swift` (`Treadmill` → `.running`, indoor, `distanceWalkingRunning`), `NativeWatchConnectivity.swift` (`.running`), `CardioTests.swift`-Tabelle. Prüfung: Swift-Tests in der CI des PRs.

## 4. Datenschutz und Spec

- [ ] 4.1 `deploy/Caddyfile` „Tempo und Steigung“. Prüfung: `git grep -n "Tempo und Steigung" -- deploy/Caddyfile`.
- [ ] 4.2 `openspec validate add-treadmill-activity --strict`.
