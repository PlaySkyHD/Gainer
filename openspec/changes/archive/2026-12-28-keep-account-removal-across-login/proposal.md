# Proposal

## Why

Meldet der Server ein Konto als gelöscht, entfernt die App dessen Fotos und lokale Datenbank und merkt sich den Auftrag in der Installationsdatenbank. Scheitern Merker und Entfernen zugleich, bleibt nur der Checkpoint als Nachweis, und die nächste Anmeldung löscht ihn: Die Daten bleiben auf dem iPhone (#1318, aus dem Review zu #1216, PR #1223). Umgekehrt löscht ein Start Daten eines wieder bestätigten Kontos, wenn sich der Merker nicht entfernen ließ.

## What Changes

- Lässt sich der Auftrag nicht in der Installationsdatenbank speichern, geht er in den Schlüsselbund. Scheitert auch das, holt ihn die nächste Anmeldung vor dem Ersetzen des Checkpoints nach oder bricht ab.
- Gehört der Checkpoint einem vorgemerkten Konto, fragt der Start zuerst den Server. Bestätigt er das Konto, bleiben dessen Daten.
- Ohne Verbindung öffnet ein vorgemerktes Konto nicht. Seine Daten entfernt dann erst ein Start mit Verbindung.
- Eine Neuinstallation verwirft Aufträge im Schlüsselbund.

Non-Goals: Hinweis auf ausstehende Löschungen, Sperrmerker `locked-account-id`, Kontolöschung auf dem Server. Security: Der Schlüsselbund speichert nur die Konto-ID, die schon im Checkpoint steht, nur auf diesem Gerät und nie in Logs. Datenschutzseite und Privacy Manifeste bleiben unverändert: kein neuer Zweck, kein neuer Empfänger. Keine Breaking Changes; Backend, Sync und MCP nicht betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `account-access`: „App reagiert auf gesperrte und gelöschte Konten“ nennt den Start mit Verbindung; neue Anforderung „Löschauftrag übersteht eine Anmeldung“.

## Impact

`mobile_auth_controller.dart`, neuer Port `PendingRemovalPlatform` mit Pigeon-Adapter, `pigeons/mobile_platform_api.dart` samt Generaten, `SecureSessionKeychain.swift`, `GainerMobilePlatform.swift` und die zugehörigen Dart- und XCTests.
