# Design

## Kontext

Die App sendet eine Cardio-Einheit einzeln über `POST /api/v1/strava/exports/cardio/{id}` (`StravaController` → `IStravaIntegrationService.RequestExportAsync`) und zeigt den Stand über `GetExportAsync`. Der Dienst prüft Verbindung (`strava_not_connected`, `strava_needs_reconnect`), Konfiguration (`strava_not_configured`), Existenz unter dem Nutzerfilter (`strava_resource_not_found`) und Herkunft (`strava_resource_imported`) und legt höchstens einen Export je Einheit und Athlet an (Spec `strava-export`, „Kein doppelter Export“). Der MCP-Server nutzt davon bisher nur `GetStatusAsync` und `UpdateSettingsAsync`.

## Entscheidungen

### Neue Tool-Klasse `GainerStravaWriteTools`

`send_cardio_session_to_strava` liegt in einer eigenen Klasse statt in `GainerBodyWriteTools`, die schon zehn Abhängigkeiten hat. Abhängigkeiten: `IStravaIntegrationService`, `ICardioSessionQueries`, `ConnectorConfirmations`, `IUserContext`. Annotationen wie `update_strava_settings`: `ReadOnly = false`, `Destructive = true` (Weitergabe an einen Drittanbieter mit Bestätigung), `Idempotent = true` (ein wiederholter Aufruf legt keinen zweiten Export an), `OpenWorld = true`. Ohne `readOnlyHint` blendet der bestehende Filter in `GainerConnectorExtensions` das Tool für lesende Verbindungen aus und weist Aufrufe ab; keine eigene Prüfung nötig.

Verworfen: das Tool in `GainerCardioTools` (reine Lese-Klasse) oder in `GainerBodyWriteTools` (fachlich Körperdaten, schon groß).

### Ablauf und Reihenfolge der Prüfungen

1. `GetStatusAsync`: nicht verbunden → Tool-Fehler „Strava is not connected; the user connects it in the Gainer app.“ (gleicher Text wie `update_strava_settings`); auf dem Server nicht konfiguriert → „Strava is not available on this server right now; …“; muss neu verbunden werden → „Strava has to be connected again; the user reconnects it in the Gainer app.“
2. `ICardioSessionQueries.GetAsync` unter dem Nutzerfilter: unbekannt oder fremd → „The cardio session was not found.“ (gleicher Text wie `get_cardio_session`).
3. `Source == healthKit` → „This session was imported from Apple Health; its recording device sends it to Strava itself.“
4. `GetExportAsync` meldet `Completed` → `WriteResult` `Unchanged` mit Zusammenfassung „Schon an Strava gesendet (Aktivität <id>).“ und dem Stand, ohne Token.
5. Sonst `ConnectorConfirmations.Check` mit der Frage „<Sportart> vom <TT.MM.JJJJ> um <HH:mm> (<n> min) an Strava senden? Strava ist ein Drittanbieter.“ Sportart ist das deutsche Label (`CardioActivityTypes.Label`), Tag und Uhrzeit lokal (`McpDates.TimeZone`), Dauer die aktive Zeit ohne Pausen in ganzen Minuten wie in `list_cardio_sessions`. Die Operation bindet Einheit und Version (`<sessionId>|<version>`), damit eine danach geänderte Einheit neu bestätigt wird.
6. Mit gültigem Token `RequestExportAsync(StravaExportKind.Cardio, sessionId)`; Ergebnis `Done` mit „An Strava übergeben, wird gesendet.“ bzw. dem passenden Stand.

Die Prüfungen 1–3 laufen vor jeder Rückfrage, damit der Nutzer nichts bestätigt, was danach scheitert. `RequestExportAsync` prüft dieselben Bedingungen erneut (Wettlauf mit Trennen in der App).

Tool-Fehler sind wie alle übrigen MCP-Fehlermeldungen Englisch und richten sich an den Assistenten; die Zusammenfassungen sind Deutsch, weil der Assistent sie dem Nutzer zeigt. Das Issue nennt den Text zur importierten Einheit auf Deutsch; inhaltlich gleich, nur in der Sprache der übrigen Tool-Fehler.

### Fehlerabbildung

Alle Fehlerfälle prüft das Tool vor der Rückfrage selbst und meldet sie mit eigenen Texten. `RequestExportAsync` prüft dieselben Bedingungen beim bestätigten Aufruf erneut; scheitert es dort nur noch durch eine Änderung dazwischen (etwa Trennen in der App), bildet das bestehende `McpWrites.RunAsync` die `StravaIntegrationException` wie bei `update_strava_settings` auf „Strava is not connected or not reachable; the user can check it in the Gainer app.“ ab. Der Ausnahmetext des Dienstes erreicht den Client nie (`security.instructions.md`). Eine eigene feinere Abbildung nur für diesen Wettlauf wäre ungetesteter Code ohne Nutzen.

### `strava` in `get_cardio_session`

Neuer optionaler Record `CardioStravaResult(StravaExportStatus Status, long? ActivityId)` als letzter Parameter von `CardioSessionResult` (Standard `null`, damit bestehende Aufrufe gültig bleiben). Gelesen über `GetExportAsync(StravaExportKind.Cardio, sessionId)`, das ohne Verbindung `null` liefert und keine Konfiguration verlangt. Der Status wird wie andere Enums als Name serialisiert (`Pending`, `Completed`). `GainerCardioTools` bekommt dafür `IStravaIntegrationService`; die Liste bleibt ohne das Feld, damit sie klein bleibt (Entscheidung im Issue).

### Guidance und Skill

- `GainerMcpGuidance.Instructions`: „Strava settings“ wird zu „Strava settings and sending a single cardio session to Strava“; „Cardio has no write tool“ wird zu „Cardio has no tool to log or change sessions“, damit die Aussage mit dem neuen Tool stimmt.
- `fitness-data-principles/SKILL.md`: Zeile „send one cardio session to Strava | `send_cardio_session_to_strava` (not for sessions imported from Apple Health) | yes“ in der Tabelle „Log and change data“, die Aufzählung der Schreibbereiche nennt den Versand, und „Cardio sessions have no write tool“ wird entsprechend präzisiert. `get_cardio_session` in der Lesetabelle nennt den Strava-Stand.
- Weitere Treffer von `git grep -n -i strava -- src/Gainer.Api/Mcp` (Zählung importierter Einheiten, `get_strava_status`, `update_strava_settings`) bleiben richtig.

## Tests

`ConnectorFlowTests.Strava.cs` mit zwei Nutzern: Strava-Optionen gesetzt, `IStravaApiClient` durch einen Fake ersetzt (kein Netz), der Hintergrund-Worker entfernt, damit der Test den Upload über `StravaExportProcessor` im Nutzer-Scope selbst anstößt. Verbindung mit über `StravaTokenVault` geschützten Tokens wie in `StravaExportTests`. Abgedeckt: Werkzeugliste mit und ohne Schreibrecht, Vorschau ohne Export, genau ein `Pending`, zweiter bestätigter Aufruf ohne zweiten Export, `get_cardio_session` mit `Pending` und nach dem Upload `Completed` mit `activityId`, `Unchanged` ohne Token, importierte Einheit, fremde Einheit, ohne Verbindung (`strava` null und Tool-Fehler), Neuverbindung nötig. `ExpectedWriteTools` und der Skill-Test auf existierende Tool-Namen laufen mit.

## Risiken

- Der Worker kann zwischen Vorschau und Bestätigung den Export abschließen; dann liefert `RequestExportAsync` den abgeschlossenen Stand, ohne erneut zu senden (Spec `strava-export`).
- Ein Aufruf bei `Processing` bestätigt nur den laufenden Versand und ändert nichts; bei `Failed` setzt er den Export wie die App auf `Pending` zurück.
