# Tasks

## 1. Backend

- [x] 1.1 Kern: `UserProfile`, Grenzen, Feldregeln, Mutation, Snapshot, feste ID. Prüfung: `UserProfileDomainTests`, `SyncContractTests` grün.
- [x] 1.2 Infrastruktur: `AppDbContext` mit Check-Constraints und Unique-Index, Handler, Abfrage, Executor, Processor, Migration `AddUserProfile`. Prüfung: `UserProfileSyncTests`, `SyncPersistenceTests` grün.
- [x] 1.3 Protokoll 8 mit Upgrade-Gate für Pull und Registrierung. Prüfung: `SyncClientApiTests` grün.
- [x] 1.4 `ConnectorWriter`, Fehler-Mapping, MCP-Tools `get_profile` und `set_profile`, Skill und Server-Anweisungen. Prüfung: `ConnectorFlowTests` grün.
- [x] 1.5 Account-Export und Kontolöschung mit Profil. Prüfung: `UserProfileSyncTests` grün.

## 2. App

- [x] 2.1 Domänenmodell mit Validierung, `ageOn` und `missingRequired`. Prüfung: `test/domain/body/user_profile_test.dart` grün.
- [x] 2.2 Codec, Sync-Repository, Konfliktwiederherstellung, Drei-Wege-Merge, Protokoll 8. Prüfung: `test/data/sync` grün.
- [x] 2.3 `ProfileRepository` mit `readProfile`, `watchProfile`, `saveProfile` und `fillMissing`. Prüfung: `test/data/profile` grün.

## 3. Spec

- [x] 3.1 `openspec validate --specs --strict` grün.
