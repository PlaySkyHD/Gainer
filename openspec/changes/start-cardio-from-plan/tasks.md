## 1. Server

- [x] 1.1 Ziel, Planbezug und Blockbezug in Modell, Validierung, Migration, Snapshots und Handlern; fehlende Felder behalten den Stand (`CardioBlockTests`, `CardioBlockPersistenceTests`)
- [x] 1.2 Zuordnung von Einheiten zu Blöcken mit Fixture `cardio-block-completion.v1.json` (`CardioBlockTests`)
- [x] 1.3 Cardio-Pläne in `TrainingScheduleProjection` und `TrainingScheduleQueries` mit Fixture `training-schedule.json` (`TrainingScheduleFixtureTests`, Integrationstest)
- [x] 1.4 Energie ohne Cardio-Zeit mit gemeinsamer Fixture (`StrengthActiveTimeTests`, `ConnectorFlowTests.Energy`)
- [x] 1.5 MCP-Tools, `GainerMcpGuidance` und Skills (`ConnectorFlowTests` mit zwei Nutzern)

## 2. App: Domäne und Sync

- [ ] 2.1 Modelle, Codec und Kopien des Ziels und der Bezüge (`cardio_block_sync_test.dart`, `cardio_block_test.dart`)
- [ ] 2.2 Zuordnung, Rhythmus und Energie mit denselben Fixtures
- [ ] 2.3 Entwurf und Controller: Block, Zieldauer, erledigter Cardio-Plan, unveränderte Vorbelegung (Controller-Tests)

## 3. Nativ

- [ ] 3.1 Pigeon-Feld, geplante Mitteilung und Ansage bei Zieldauer (XCTest `CardioTests`, CI-Job der iOS-Tests)

## 4. Oberfläche

- [ ] 4.1 Block-Sheet mit Ziel und Planeditor mit „Starten“ (Widget-Tests, Golden)
- [ ] 4.2 Start-Sheet mit Vorbelegung und Zieldauer, Live-Ansicht mit Restzeit und Rückkehr (Widget-Tests)
- [ ] 4.3 Trainingskarte und „Cardio anhängen“ (Widget-Tests, Golden, Textgröße 1,3/1,5/2,0)
