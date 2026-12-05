# Tasks

## 1. Backend: Löschdienst und Marker

- [x] 1.1 `IAccountDeletionService` mit `AccountDeletionResult` (`Deleted`, `NotFound`, `NotDeactivated`) in `Gainer.Core.Access`; Entität `DeletedAccountSession` (`identity.deleted_account_sessions`, ohne Fremdschlüssel) samt Migration. Prüfung: `ModelSnapshotTests`, `PendingMigrationCheckTests`, `PersistenceModelTests`.
- [x] 1.2 `AccountDeletionService` (D1, D2, D6): Vorprüfung, Strava-Abmeldung (D5), Transaktion mit Rollensperre, erneute Prüfung, Marker für App-Sitzungen, Schrittliste, Bereinigung (D4), Log „Konto gelöscht“ nur mit GUID. Prüfung: `AccountDeletionTests`.
- [x] 1.3 Wächtertest: jeder Entitätstyp mit Nutzerbezug hat einen Schritt; Nachweis, dass ein fehlender Schritt den Test rot macht (Test mit gekürzter Schrittliste). Prüfung: `AccountDeletionCoverageTests`.
- [x] 1.4 Integrationstest: zwei Konten mit Zeilen in jeder nutzerbezogenen Tabelle, eines gelöscht; danach keine Zeile mit dessen ID außer Markern, zweites Konto unverändert. Prüfung: `AccountDeletionTests`.
- [x] 1.5 Strava: Abmeldung mit Fake-Client einmal aufgerufen; bei Fehler trotzdem gelöscht. Prüfung: `AccountDeletionTests`.

## 2. Backend: Endpunkt und Refresh-Signale

- [x] 2.1 `DELETE /api/v1/account-operator/accounts/{id}`: 204, 404, 409 `account_not_deactivated`, 409 `operator_self_deletion`, 403 für Nicht-Admins; OpenAPI aktualisiert. Prüfung: `AccountAdministrationApiTests`.
- [x] 2.2 `DeviceSessionService.RefreshAsync`: `AccountDeactivated` (D3) und `AccountDeleted` (Marker) bis 90 Tage; Reaktivierung und Ablauf liefern `invalid_refresh_token`; `AuthenticationController` mappt auf `account_deactivated`/`account_deleted`. Bereinigung beim Deaktivieren (D4). Prüfung: `AuthenticationApiTests`.
- [x] 2.3 `AccountSignalCleanupWorker` bereinigt täglich (D4); Ablehnung unter der Sperre nach Reaktivierung; Connector-Tokens ohne Kontosignal. Prüfung: `AccountDeletionTests` (`TheDailyCleanupRemovesExpiredSignalsAndSurvivesFailures`, `AReactivationBeforeTheLockStopsTheDeletion`, `ConnectorTokensNeverCarryAnAccountSignal`).

## 3. App

- [x] 3.1 API-Client reicht den Code eines abgelehnten Refresh weiter; `deleteOperatorAccount(id)`. Prüfung: `test/data/api/api_client_test.dart`.
- [x] 3.2 `MobileAuthController`: `account_deleted` löscht lokale Datenbank und Checkpoint nur dieses Kontos und zeigt den Löschhinweis; `account_deactivated` behält den Checkpoint, zeigt „Dieses Konto ist gesperrt.“ und versucht beim Start erneut; beides beim Start und während der Nutzung. Prüfung: `test/data/services/mobile_auth_controller_test.dart`.
- [x] 3.3 Kontoverwaltung: „Endgültig löschen …“ nur für deaktivierte fremde Konten, Rückfrage, Fortschritt, Erfolg, Fehler mit „Erneut versuchen“, offline „Online erforderlich“, Textgröße 2 ohne Überlauf. Prüfung: `test/ui/access/account_operator_screen_test.dart`; Goldens der Kontoverwaltung über `goldens.yml` erneuert.
- [x] 3.4 Anmeldebildschirm zeigt die beiden Hinweise. Prüfung: `test/ui/access/auth_screen_test.dart`.
- [x] 3.5 Gelöschtes Konto mit gescheitertem Entfernen öffnet nicht offline (Merker vor dem Entfernen); gemeinsamer Pfad-Helfer für Öffnen und Löschen; 404 beim Löschen entfernt die Zeile. Prüfung: `mobile_auth_controller_test.dart` („a deleted account whose removal failed stays closed offline“, ohne Fix rot), `test/data/local/local_database_path_test.dart`, `account_operator_screen_test.dart`.

## 4. Datenschutzseite und Runbook

- [x] 4.1 `deploy/Caddyfile` `/datenschutz`: Löschung auf Anfrage, Backups bis zu 12 Monate, erneute Löschung nach Wiederherstellung, Konto-GUID bis zu 90 Tage; Satz „in der App ist das noch nicht möglich“ entfernt. Edge-Smoke in `ci.yml` prüft die neuen Sätze (Beleg: CI-Job am PR-Head).
- [x] 4.2 `deploy/RUNBOOK.md`: Abschnitt „Löschanfragen“ (Ablauf, Textvorlage, Löschliste, erneute Ausführung nach Wiederherstellung, 90-Tage- und Gerätegrenze, `BACKUP_KEEP_MONTHLY`); alter Satz im Abschnitt „Externes TestFlight / Beta App Review“ ersetzt. Prüfung: Diff und `openspec validate --specs --strict`.

## 5. Abschluss

- [x] 5.1 `dotnet format --verify-no-changes`, betroffene Testklassen, `flutter analyze`, betroffene Flutter-Tests, `dart format --set-exit-if-changed` grün.
