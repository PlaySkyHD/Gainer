# Tasks

## 1. Server: Herkunft, Feld und Protokoll

- [x] 1.1 `CardioSessionSources.Manual` in `Known`, `CardioSession.AverageHeartRateBpm` (25–250) samt `CardioSessionValues`, `CardioSessionSnapshot`, `CardioSessionSummary`, Validierung, EF-Mapping (Check-Constraints `CK_cardio_sessions_source`, `CK_cardio_sessions_average_heart_rate`), Handler, `TrainingSnapshots` und Migration `AddManualCardio`. Prüfung: `CardioSessionSyncPersistenceTests` (neuer Fall: `manual` und Ø-Puls 140 kommen per Push an und im Pull zurück, Ø-Puls 251 ist ein Validierungsfehler) und `PostgreSqlMigrationTests` (Migration erhält vorhandene Einheiten).
- [x] 1.2 Protokoll 17: `SyncProtocol.ManualCardioVersion` und `CurrentVersion`, `SyncResourceProtocol.ProtocolSeventeen` mit `MinimumVersions[CardioSession]`. Prüfung: `SyncContractTests` (Fenster 2–17, `TypesNewerThan(16)` enthält `CardioSession`, Gleichheit der Konstanten) und `SyncClientApiTests` (Pull unter 17 ergibt `upgrade_required`).
- [x] 1.3 Ø-Puls im Lesemodell: `CardioHeartRate.AverageOr` und Nutzung in `CardioSessionQueries.ListAsync` und `GainerCardioTools.Session` (oberer Wert und `metrics`); `update_cardio_session` reicht das Feld durch. Prüfung: Test aus 2.1 (Ø 140 in `list_cardio_sessions` und `get_cardio_session`) und `AssistantChangesOwnCardioSessions` (Feld bleibt beim Ändern).

## 2. Server: Tool `log_cardio_session`

- [x] 2.1 `ConnectorFlowTests.CardioLog.cs` mit zwei Nutzern, zuerst rot: Lauf gestern 18:00, 30 min, 5 km legt genau eine Einheit `manual` mit App-Namen, leerer Reihe, Intervall 5 s an; identischer Aufruf ergibt `AlreadyDone`; Nutzer B sieht sie nicht; Ø-Puls 140 erscheint in beiden Lese-Tools; Überschneidung 50 % (importierte Einheit) lehnt mit Sportart, Start, Dauer, Herkunft und Verweis auf `update_cardio_session` ab, 40 % legt an; `again` überspringt die Überschneidung nicht; ungültige Werte (Sportart, 0/1441 min, Tag vor 31 Tagen, Ende in der Zukunft, 1001 km, 20 001 kcal, Ø-Puls 251) sind Tool-Fehler ohne Einheit; ohne Schreibrecht fehlt das Tool; ein aktiver Schreiber unter Protokoll 17 wird abgewiesen. Prüfung: `dotnet test tests/Gainer.IntegrationTests --filter FullyQualifiedName~ConnectorFlowTests.Assistant` (neue Tests).
- [x] 2.2 Energie im selben Testteil: Lauf 5 km in 30 min ergibt `speed` mit „aus Tempo geschätzt“, Crosstrainer `met` mit „aus Dauer und Gewicht geschätzt“, `energyKcal` 350 ergibt `manual`, ohne Check-in-Gewicht bleiben Energie und Methode leer; ein Ø-Puls ergibt kein `heartRate`. Prüfung: Testfilter wie 2.1.
- [x] 2.3 `CardioSessionOverlap` (Core) mit Unit-Test der Grenzen (50 % genau, knapp darunter, kein gemeinsamer Abschnitt, Berührung), `CardioSessionOverlapException`, `IConnectorWriteSession.CreateCardioSessionAsync` mit Prüfung in der Schreibsitzung. Prüfung: `dotnet test tests/Gainer.UnitTests --filter FullyQualifiedName~CardioSessionOverlapTests` und Tests aus 2.1.
- [x] 2.4 `McpWrites.StartUtc` aus `GainerWorkoutWriteTools` herauslösen, gemeinsame Hilfe für den Namen der verbundenen App (`ConnectorClientNames`) aus `GainerFeedbackTools` herauslösen, `GainerCardioLogTools` mit `log_cardio_session` anlegen und registrieren; `ExpectedWriteTools` und `ConnectorFlowTests.Parity` ergänzen. Prüfung: Tests aus 2.1, `ConnectorFlowTests.Writes` (Werkzeugliste), bestehende `log_workout`- und Feedback-Tests.

## 3. Strava

- [x] 3.1 `StravaExportTests` zuerst rot: der Worker reiht `manual` nicht ein; nach Einzeln senden legt er sie über `CreateActivityAsync` (Fake) mit Name, `sport_type` `Run`, Ortszeit, 1800 s, 5000 m, Beschreibung und ohne `trainer` an, speichert die ID, lädt nichts hoch und sendet beim nächsten Lauf nicht erneut; Rad-Ergometer wird `Ride` mit `trainer`. Prüfung: `dotnet test tests/Gainer.IntegrationTests --filter FullyQualifiedName~StravaExportTests`.
- [x] 3.2 `IStravaApiClient.CreateActivityAsync` (`POST /activities`, Formular, Antwort `id`) mit `StravaApiClientTests` (Pfad, Felder, Bearer, 201 mit ID, 4xx als `Rejected`); `StravaActivityContent.ForManualCardio` mit `StravaActivityContentTests`; `StravaExportProcessor` (Einreihen ohne `manual`, Versandweg); Fakes in `ConnectorFlowTests.Strava.cs` und `AccountDeletionTests.cs` ergänzen. Prüfung: Testfilter `~StravaApiClientTests|~StravaExportTests|~ConnectorFlowTests.Strava` und `dotnet test tests/Gainer.UnitTests --filter FullyQualifiedName~StravaActivityContentTests`.

## 4. App

- [x] 4.1 Modell: `CardioSessionSource.manual`, `isLoggedByAssistant`, `averageHeartRateBpm` in `CardioSession` (Konstruktor, `fromJson`, `toJson`, `copyWith` erhält es), Bereinigung in `cardio_repository.dart` (25–250), Sync-Codec. Prüfung: `flutter test test/data/sync/cardio_sync_codec_test.dart test/data/cardio/cardio_repository_test.dart` (Feld und Herkunft bleiben beim Speichern der Notiz erhalten).
- [x] 4.2 Automatischer Export nach Apple Health überspringt `manual`, Einzel-Export bleibt erlaubt. Prüfung: `flutter test test/data/health/health_workout_auto_exporter_test.dart`.
- [x] 4.3 Import überspringt einen nachgetragenen Lauf (`skippedOverlap`). Prüfung: `flutter test test/data/health/health_activity_importer_test.dart`.
- [x] 4.4 Detailansicht: Zeile „Nachgetragen“ mit App-Namen an der Stelle der Import-Zeile, „In Apple Health sichern“ bleibt; Ø-Puls aus dem Feld in den Kennzahlen, im Kalender und im Trainings-Tagebuch, ohne Wert keine Angabe. Prüfung: `flutter test test/ui/cardio/cardio_detail_logged_test.dart test/ui/cardio/cardio_diary_test.dart test/ui/calendar` (neue bzw. betroffene Tests).
- [x] 4.5 `nativeSyncProtocolVersion` 17 samt Kommentar. Prüfung: `flutter test test/data/sync`, `flutter analyze`, `dart format --set-exit-if-changed lib test`, `python3 scripts/check_dart_cognitive_complexity.py`.

## 5. Guidance, Skill, Doku

- [x] 5.1 `GainerMcpGuidance.Instructions`: Nachtragen mit `log_cardio_session` für Einheiten, die nicht aus Apple Health kamen, vorher Werte nennen; nachgetragene Energie zählt nicht zur Tagesaktivität. `fitness-data-principles/SKILL.md`: Satz „There is no tool to log cardio“ ersetzen, Herkunft `manual`, Tabellenzeile, Hinweis zum Aktivitätsausgleich; übrige Treffer von `git grep -n -i -E "log cardio|no write tool|healthKit|source" -- src/Gainer.Api/Mcp` prüfen. README-Zeile. Prüfung: Skill-Test in `ConnectorFlowTests` (Tool-Namen existieren).

## 6. Abschluss

- [x] 6.1 `dotnet build` ohne Warnungen, `dotnet format --verify-no-changes`, `contracts/openapi/Gainer.Api.json` unverändert; betroffene Integrationstests (`ConnectorFlowTests`, `Strava`, `Sync`, `CardioSession`) und `dotnet test tests/Gainer.UnitTests` grün; `openspec validate mcp-cardio-nachtragen --strict`.
- [x] 6.2 Swift und die volle App-Suite prüft die PR-CI (keine Swift-Änderung).
