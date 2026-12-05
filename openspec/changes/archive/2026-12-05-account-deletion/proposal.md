# Proposal

## Why

Gainer kann ein Konto nur deaktivieren, nicht löschen. Die Datenschutzerklärung verweist Löschanfragen per E-Mail an den Betreiber, der sie bisher nicht vollständig erfüllen kann (Issue #637). Gainer läuft nur über externes TestFlight; eine Selbstlöschung in der App ist nicht geplant. #644 (Einwilligung Gesundheitsdaten) baut auf dem Löschweg und dem Gerätesignal `account_deleted` auf.

## What Changes

- **Löschdienst** `IAccountDeletionService.DeleteAsync(accountId)` (Core-Schnittstelle, Umsetzung in Infrastructure): löscht in einer Transaktion alle Zeilen des Kontos in einer zu den Fremdschlüsseln passenden Reihenfolge (Sync-Metadaten, Fachdaten, Strava, Sitzungen, Einladung, KI-Zustimmung, Identity-Zeilen inkl. Passkeys, zuletzt den Identity-Nutzer). Er sperrt wie die Statusänderung die Admin-Rollenzeile und prüft den Kontostand nach der Sperre erneut.
- **Strava** wird vor der Transaktion best-effort abgemeldet (bestehender Client mit Timeout und Wiederholung); ein Fehler verhindert die Löschung nicht und wird ohne Token protokolliert.
- **Endpunkt** `DELETE /api/v1/account-operator/accounts/{id}`: `204`, `404`, `409 account_not_deactivated` (aktiv oder ausstehend), `409 operator_self_deletion`; Nicht-Admins `403`.
- **Gerätesignal:** App-Sitzungen eines gelöschten Kontos bleiben als Marker (Sitzungs-ID, Token-Hashes, Konto-GUID, Zeitpunkt) in einer eigenen Tabelle `identity.deleted_account_sessions` ohne Fremdschlüssel. Ein Refresh mit so einem Token liefert `401 account_deleted`, ein Refresh mit einer widerrufenen Sitzung eines deaktivierten Kontos `401 account_deactivated`. Beide Signale gelten 90 Tage ab Widerruf; ältere Marker und widerrufene Sitzungen entfernt die Bereinigung beim Deaktivieren und Löschen.
- **Vollständigkeits-Wächter:** Ein Test listet alle EF-Entitätstypen mit Nutzerbezug (`UserId`, `AccountId`, `OwnerUserId` oder Fremdschlüssel auf den Nutzer) und verlangt für jeden einen Löschschritt. Ein Integrationstest füllt jede dieser Tabellen für zwei Konten, löscht eines und prüft, dass nur die Marker bleiben und das zweite Konto unverändert ist.
- **App, Kontoverwaltung:** Deaktivierte fremde Konten bekommen „Endgültig löschen …“ (rot) mit Cupertino-Rückfrage, Fortschritt, Erfolgshinweis „Konto gelöscht“, Fehler mit „Erneut versuchen“ und „Online erforderlich“.
- **App, Gerät der Person:** `401 account_deleted` löscht lokale Datenbank und Checkpoint nur dieses Kontos und zeigt „Dieses Konto wurde gelöscht. Die Daten auf diesem Gerät wurden entfernt.“ `401 account_deactivated` behält den Checkpoint, zeigt „Dieses Konto ist gesperrt.“ und versucht den Refresh bei jedem App-Start erneut.
- **Datenschutzseite** (`deploy/Caddyfile`): Löschung auf Anfrage, Backups bis zu 12 Monate, erneute Löschung nach Wiederherstellung, Konto-GUID bis zu 90 Tage; Edge-Smoke in `ci.yml` angepasst. Diese Nutzerentscheidung aus #637 ersetzt die bisherige Regel „Backup-Aufbewahrung ohne Höchstfrist“ (ios-app); das Runbook verlangt, die Seite anzupassen, wenn `BACKUP_KEEP_MONTHLY` über 12 steigt.
- **Runbook** (`deploy/RUNBOOK.md`): Abschnitt „Löschanfragen“ mit Ablauf, Textvorlage, Löschliste und erneuter Ausführung nach einer Wiederherstellung; der bisherige Satz „Eine Kontolöschung in der App gibt es noch nicht …“ entfällt.
- Non-Goals: Selbstlöschung, Bereinigung von Backups, Datenexport durch den Betreiber, MCP-Tool (MCP hat nie Betreiberrechte), neue Ausnahme in `security.instructions.md`.
- Security: Der Betreiber sieht keine Fitnessdaten; die Löschung gibt nur Statuscodes zurück. Marker enthalten keine personenbezogenen Daten außer der Konto-GUID. Breaking Changes: keine (neue Fehlercodes auf bestehendem 401).

## Capabilities

### New Capabilities

### Modified Capabilities
- `account-access`: Kontolöschung, Gerätesignale für gesperrte und gelöschte Konten, Löschen in der Kontoverwaltung.
- `operations`: Runbook-Ablauf für Löschanfragen.
- `ios-app`: Datenschutzseite nennt Löschung, Backup-Frist und Signaldauer (Seite lebt in dieser Capability).

## Impact

- Backend: `src/Gainer.Core/Access`, `src/Gainer.Infrastructure/Persistence` (Dienst, Marker-Entität, Migration), `DeviceSessionService`, `AccountStatusService`, `AccountOperatorAccountsController`, `AuthenticationController`, `contracts/openapi/Gainer.Api.json`.
- App: `account_operator_screen.dart`, `mobile_auth_controller.dart`, API-Client, Auth-Bildschirm.
- Betrieb: `deploy/Caddyfile`, `deploy/RUNBOOK.md`, `.github/workflows/ci.yml` (Edge-Smoke).
