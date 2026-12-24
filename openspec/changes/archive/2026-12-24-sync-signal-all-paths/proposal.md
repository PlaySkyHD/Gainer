# Proposal

## Why

Erzwingt der Nutzer unter „Sync & Gerät“ den lokalen Stand, startet die Seite direkt am `SyncRepository` einen Sync. Das Widget „Heute“ und die Erinnerungen erfahren davon nichts und zeigen bis zum Schließen der Seite den alten Stand (#1166). Dieselbe Lücke haben der Gerätewechsel und „Serverstand nutzen“: Das Signal sitzt im `AccountScope` statt an der Stelle, die Serverdaten übernimmt.

## What Changes

- `SyncRepository` meldet über `onServerStateApplied` jeden beendeten Lauf, den Gerätewechsel und „Serverstand nutzen“, auch nach einem Fehler.
- `AccountScope` leitet das Signal an Widget und Erinnerungen weiter; der eigene Aufruf in `_synchronizeAndRefresh` entfällt.

Non-Goals: übrige Nacharbeiten eines Syncs (Status, Listen neu laden, Health-Export), Änderungen am Widget selbst, Backend und Sync-Protokoll. Keine sichtbare Gestaltung ändert sich. Keine Breaking Changes. Security: nicht betroffen, nur lokale Daten des angemeldeten Kontos; nach dem Ende der Sitzung ignorieren beide Empfänger das Signal.

## Capabilities

### New Capabilities

### Modified Capabilities
- `ios-app`: „Widget Heute“ ohne die Ausnahme für „Lokalen Stand erzwingen“, neues Szenario „Sync nach dem Erzwingen“.
- `reminders`: „Nur bei offenem Anlass erinnern“ mit Szenario für einen vom Server übernommenen Check-in.

## Impact

- `apps/mobile/lib/data/repositories/sync/sync_repository.dart`
- `apps/mobile/lib/data/services/auth/mobile_auth_controller.dart`
- `apps/mobile/test/data/services/mobile_auth_controller_test.dart`, `apps/mobile/test/data/sync/sync_repository_test.dart`
