# Tasks

## 1. Core

- [x] 1.1 `ShareLinkKind.Cardio`, `ShareLinkTarget`/`ShareLinkRequest` mit `CardioSessionId`, `ShareLinkRules.Validate` (nur `cardioSessionId`, Körpergewicht und Mahlzeiten aus, Wire `cardio`); belegt durch `ShareCardioSnapshotsTests.RulesNeedOnlyTheCardioSessionAndKeepBodyWeightAndMealsOff`.
- [x] 1.2 `GpsTrackThinning.KeptIndicesOfSegments` mit eigenen Segmentanfängen; bestehende Fixture-Tests grün, neuer Fall für Stücke in `GpsTrackFixtureTests`.
- [x] 1.3 `ShareCardioRoute`: Verdecken (Punkte und Verbindungen), RDP auf ≤ 500 Punkte, Projektion ohne Koordinaten, Tempostufen (Port `tempoFractions`), Kilometermarken außerhalb der Kreise; `ShareCardioRouteTests` und `ShareCardioTempoTests` für Rundlauf mit zweitem Durchgang, Bahn ganz verdeckt, lange Strecke, Pausen, Sprung über den Start, vereinfachte Verbindungen um den Start und gleich schnelle Strecke.
- [x] 1.4 `ShareCardioSnapshots`: Kopf, Splits, Höhenprofil (Port `GpsElevation`, ≤ 300 Punkte), Bestzeiten, Puls (Kurve ≤ 300 über aktive Zeit, Zielbereich/Phasen, Zeit im Zielbereich), Überschrift, ohne Puls kein bpm; gemeinsamer Kurvenkompressor mit `ShareWorkoutHeartRates`; Unit-Tests.

## 2. Infrastructure

- [x] 2.1 `ShareLink.CardioSessionId`, Prüfbedingungen in `AppDbContext`, Migration `ShareLinksCardio` per `dotnet ef migrations add` und `dotnet format`; Migrationstest bzw. Integrationstest speichert einen Cardio-Link.
- [x] 2.2 `ShareLinkStore` und `AccountDataExportQuery` mit `CardioSessionId`; Integrationstest mit zwei Nutzern.

## 3. Api

- [x] 3.1 `ShareSnapshotBuilder` mit Cardio-Zweig (Einheit, Strecke, frühere Bestzeiten nur des Nutzers der Sitzung, 7-Tage-Regel); Integrationstests in `ShareLinksCardioTests` (Erstellen, fremde Einheit, ohne Distanz, Strecke ausstehend, nach 7 Tagen, keine Koordinaten im Snapshot, Puls aus/an).
- [x] 3.2 Verträge `ShareLinkContracts` mit `CardioSessionId`, Controller und Export; OpenAPI `contracts/openapi/Gainer.Api.json` neu erzeugt.
- [x] 3.3 `SharePageCardio` und `SharePage` (Dispatch, Art, Beschreibung, Inhalte, CSS); `SharePageTests`: Abschnitte, Rad km/h, ohne Strecke, verdeckte Bahn, keine Ids und keine fremden Hosts, CSP-Hash passt.
- [x] 3.4 MCP `create_share_link` mit `kind: cardio`, `cardioSessionId`, `includeHeartRate` als `bool?` je Art, Hinweis „Start und Ziel sind auf 200 m verdeckt“, `list_share_links` mit `cardioSessionId`; Skill-Zeile in `fitness-data-principles`; `ConnectorFlowTests` mit zwei Nutzern (Bestätigung, fremde Einheit, Standard aus, Training weiter Standard an).

## 4. App

- [x] 4.1 `ShareLinkKind.cardio`, `ShareLinkTarget.cardio`, Standardinhalte je Art, API-Modelle und Repository mit `cardioSessionId`; Tests in `share_link_repository_test.dart`.
- [x] 4.2 Teilen-Sheet für Cardio (feste Zeile aus den Teilen der Einheit wie `SharePage.CardioParts`, Hinweis zum Verdecken, „Puls“ aus und nur mit Pulsdaten, „Notizen“, Fehlertext 404), Liste „Geteilte Links“ mit „Cardio“; Widget-Tests in `test/ui/sharing/share_link_cardio_test.dart`, Unit-Tests in `test/domain/sharing/share_link_cardio_test.dart`.
- [x] 4.3 Taste „Teilen“ im Cardio-Detail nur mit Strecke oder Distanz, Verdrahtung in `CardioFeature` und `mobile_shell.dart`; Widget-Tests.

## 5. Datenschutz und Abschluss

- [x] 5.1 `deploy/Caddyfile`: Abschnitte „Standort“ und „Geteilte Seiten“ um Cardio ergänzt; geprüft durch neue `grep`-Zeilen im CI-Schritt der Datenschutzseite (`ci.yml`).
- [x] 5.3 Community-Dateien `SECURITY.md`, `ACCESSIBILITY.md` und `README.md` um geteilte Cardio-Einheiten ergänzt; geprüft per `git grep -n Cardio-Einheit -- SECURITY.md ACCESSIBILITY.md README.md`.
- [x] 5.2 Prüfungen: `dotnet format --verify-no-changes`, betroffene Testklassen, `flutter analyze`, `dart format`, betroffene Flutter-Tests, Komplexitätsprüfung, `graphify update .`, `openspec validate teilen-cardio --strict`.

## Workflow follow-up

- openspec-verify-change, gainer-review, Commit, Archivierung im selben PR, code-review (höchstens 3 Runden, ohne Codex), pr-delivery, Retro.
- Nachweis auf einem echten iPhone (Taste und Sheet im Cardio-Detail) bleibt nach dem Merge offen.
