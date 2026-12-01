# Tasks

## 1. Backend

- [ ] 1.1 `CardioActivityTypes` mit allen Wire-Namen, Label, Leistung und Indoor; Validierung lehnt Leistung bei Arten ohne Leistung ab. Prüfung: Unit-Tests in `CardioSessionTests`.
- [ ] 1.2 Check-Constraint in `AppDbContext`, Migration `AddCardioActivityTypes`, `dotnet format`. Prüfung: Integrationstest, bestehende Rad-Ergometer-Einheit bleibt unverändert, Laufeinheit lässt sich speichern.
- [ ] 1.3 Protokoll 9: `SyncResourceProtocol`, `SyncContracts`, `CardioSession` verlangt 9. Prüfung: `SyncContractTests`, Upgrade-Gate in Integrationstest.
- [ ] 1.4 Strava: Name, TCX-Sport, `sport_type` und `trainer` je Sportart. Prüfung: `StravaActivityContentTests`.
- [ ] 1.5 MCP: `activityLabel` in den Cardio-Tools, Skill-Zeile. Prüfung: `ConnectorFlowTests`.

## 2. App

- [ ] 2.1 `CardioActivityType` mit allen Arten, Symbol, `hasPower`, `isIndoor`; `nativeSyncProtocolVersion` 9. Prüfung: Domänen- und Codec-Tests.
- [ ] 2.2 `lastActivityType` in den Cardio-Einstellungen, Zeile „Gerät“ im Start-Sheet, Start und Angebot nach dem Krafttraining mit der zuletzt genutzten Sportart. Prüfung: Widget-Tests, Textgröße 2.
- [ ] 2.3 Anzeige von Label und Symbol in Tagebuch, Kalender, Detail und Live; „Ø Leistung“ nur bei Arten mit Leistung. Prüfung: Widget-Tests.
- [ ] 2.4 Statistik-Filter nach Sportart, „Aerobe Form“ nur bei Leistung. Prüfung: Widget-Test, Textgröße 2.

## 3. iOS

- [ ] 3.1 `NativeHealthKit.swift`: Zuordnung Sportart → Workout-Typ, Indoor-Metadatum, Distanzprobe; Berechtigung um `distanceWalkingRunning`. Prüfung: Swift-Review Zeile für Zeile, Swift-Test, CI-Build.

## 4. Spec

- [ ] 4.1 `openspec validate add-cardio-activity-types --strict`, im selben PR archivieren, danach `openspec validate --specs --strict`.
