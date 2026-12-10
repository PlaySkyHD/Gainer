# Tasks

## 1. Tests zuerst

- [x] 1.1 `ConnectorFlowTests.Strava.cs` mit zwei Nutzern, Strava-Fake und ohne Hintergrund-Worker anlegen: Werkzeugliste mit und ohne Schreibrecht, Vorschau ohne Export, genau ein `Pending` nach Bestätigung, zweiter Aufruf mit demselben Token als `Unchanged` ohne zweiten Export, `Unchanged` ohne Token bei `Processing` und `Completed` (mit Aktivitäts-ID), fehlgeschlagener Export erst nach Bestätigung zurück auf `Pending`, importierte Einheit, fremde Einheit, ohne Verbindung (auch für unbekannte und importierte Einheit), Neuverbindung nötig (auch bei fehlgeschlagenem Export), Strava auf dem Server nicht eingerichtet (mit und ohne Verbindung), Fehlertexte exakt; beobachtetes Rot vor der Umsetzung. Prüfung: `dotnet test tests/Gainer.IntegrationTests --filter FullyQualifiedName~ConnectorFlowTests`.
- [x] 1.2 Im selben Test `get_cardio_session`: `strava` null ohne Verbindung (Nutzer B), `Pending` nach dem Senden, `Processing` während Strava verarbeitet und `Completed` mit `activityId` nach dem Upload über den Fake; Nutzer B sieht keinen Export von Nutzer A. Prüfung wie 1.1.
- [x] 1.3 `ExpectedWriteTools` in `ConnectorFlowTests.Writes.cs` um `send_cardio_session_to_strava` ergänzen. Prüfung wie 1.1.

## 2. Umsetzung

- [x] 2.1 `GainerStravaWriteTools` mit `send_cardio_session_to_strava` (Prüfreihenfolge mit eigenen Fehlertexten, Vorschau, Bestätigung, `RequestExportAsync` über `McpWrites.RunAsync`) anlegen und in `GainerConnectorExtensions` registrieren. Prüfung: Tests aus 1.1.
- [x] 2.2 `get_cardio_session` um `strava` (`CardioStravaResult`) erweitern und die Tool-Beschreibung ergänzen. Prüfung: Test aus 1.2.
- [x] 2.3 `GainerMcpGuidance.Instructions` und `Skills/fitness-data-principles/SKILL.md` (Tabelle, Aufzählung, Cardio-Aussage, Lesezeile) anpassen. Prüfung: Skill-Test in `ConnectorFlowTests` (Tool-Namen existieren) und `git grep -n -i strava -- src/Gainer.Api/Mcp` durchgesehen.

## 3. Abschluss

- [x] 3.1 Build mit Analyzern (`dotnet build`), `dotnet format --verify-no-changes`, OpenAPI-Datei unverändert bzw. mitcommittet. Prüfung: Build ohne Warnungen als Fehler.
- [x] 3.2 Betroffene Tests: `--filter FullyQualifiedName~ConnectorFlowTests` und `--filter FullyQualifiedName~Strava` grün; `openspec validate mcp-strava-einzeln-senden --strict`.
