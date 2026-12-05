## 1. Backend-Domäne und Persistenz

- [x] 1.1 Core: `TrainingRestSettings`-Entity, Grenzen/Standardwerte, `TrainingRestSettingsIdentity` (UUID v8, Fixture `contracts/fixtures/training-rest-settings-id.json`), Change, Mutation, Snapshot, Handler-/Query-Schnittstellen, Ausnahmen; `ResourceKind.TrainingRestSettings = 17`. Prüfung: `tests/Gainer.UnitTests/TrainingRestSettingsTests.cs` (Grenzen 5/1800 und 4/1801, mindestens ein Feld, ID-Fixture).
- [x] 1.2 Protokoll 12 in `SyncResourceProtocol` und `SyncProtocol` samt Paritätstest. Prüfung: `SyncContractTests`.
- [x] 1.3 Infrastruktur: `AppDbContext`-Konfiguration, Migration `AddTrainingRestSettings`, Handler, Queries, DI, Sync-Payload mit Unterscheidung fehlt/null, `SyncMutationExecutor`/`SyncMutationProcessor`. Prüfung: `tests/Gainer.IntegrationTests/TrainingRestSettingsSyncTests.cs` (Erstanlage 90/180, Konflikt, gleiche Werte quittiert mit neuer Version, Replay ohne neuen Batch, ungültige Payloads, zwei Konten, upgrade_required für Protokoll 11, Export enthält Ressource, Kontolöschung).

## 2. MCP

- [x] 2.1 `IConnectorWriteSession.SaveTrainingRestSettingsAsync` und Connector-Writer. Prüfung: Connector-Flow-Tests.
- [x] 2.2 Tools `get_training_rest_settings` und `set_training_rest_settings` mit Validierung vor Rückfrage, Bestätigung, Recheck der Version und Protokoll 12; Registrierung, Server-Anweisungen und Skill-Text. Prüfung: `tests/Gainer.IntegrationTests/ConnectorFlowTests.TrainingRestSettings.cs` (Get unkonfiguriert, Set mit Token 90/240, ohne Schreibscope kein Tool, falsches Token, Versionswechsel, Protokoll 11, zweites Konto unverändert) und Schema-Test.

## 3. App-Sync und Repository

- [x] 3.1 Domänenmodell `TrainingRestSettings` (Standardwerte, Grenzen, JSON) und Protokoll 12 in der App. Prüfung: `test/domain/models/timer/training_rest_settings_test.dart`.
- [x] 3.2 Codec, Normalisierung, Aggregattyp, Konfliktwiederherstellung, Feld-Merge mit genannten Feldern und Standardbasis. Prüfung: `test/data/sync/training_rest_settings_sync_test.dart` und Erweiterung `three_way_merge_test.dart`.
- [x] 3.3 `TrainingRestSettingsRepository` (read/watch/save, keine Mutation ohne Unterschied, pending-Status, Geräteübergabe-Sperre) und Verdrahtung im Konto-Scope. Prüfung: `test/data/timer/training_rest_settings_repository_test.dart` (offline 90 → Body nur Aufwärmen, Neustart behält, Pull eines anderen Geräts, fremde Änderung je Feld, Konflikt).

## 4. Timer und Training

- [x] 4.1 `RestKind` und `nextKind` im `RestTimerState` samt Speicherung; alter Zustand lädt als Normal. Prüfung: `rest_timer_state_test.dart`, `rest_timer_store_test.dart`.
- [x] 4.2 Controller: Vorgaben beobachten, Bereit-Dauer = Vorgabe, Schließen/Quittieren auf Vorgabe, Schnellstart je Art, Satzart setzen, Sync ändert laufende Pause nicht. Prüfung: `rest_timer_controller_test.dart`, `rest_timer_auto_start_test.dart`.
- [x] 4.3 Große Timeransicht mit Schnellstarts und Editor „Pausenzeiten“ in „Timer bearbeiten“. Prüfung: `rest_timer_widgets_test.dart`, `rest_timer_options_test.dart` (Speichern, Abbrechen, Fehler mit Wiederholen, Textgröße 1,3/2, Semantik), Goldens über `goldens.yml`.
- [x] 4.4 Workout-ViewModel meldet Satzart bei erstmals vollständigem Satz und genau einmal bei „Als Aufwärmsätze eintragen“. Prüfung: `rest_timer_auto_start_test.dart` (ViewModel mit Timer), `rest_timer_workout_test.dart`.

## 5. Abschluss

- [x] 5.1 `dotnet build`, `dotnet format Gainer.slnx --verify-no-changes`, `flutter analyze`, `dart format --set-exit-if-changed lib test pigeons`, OpenSpec strict.
