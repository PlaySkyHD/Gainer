# Proposal: Zeitlimit für Folgentests des Wassertags

## Why

Zwei Tests in `foreign_change_merge_test.dart` spielen alle Folgen aus vier Schritten in je einem Test gegen die Datenbank. Auf ausgelasteten Rechnern überschreiten sie das Standardlimit von 30 Sekunden, obwohl der Sync richtig arbeitet (beobachtet bei #1217). Die Folgemeldung `Can't re-open a database after closing it` sieht wie ein Sync-Fehler aus und löst unnötige Untersuchungen aus (#1341).

## What Changes

- Genau diese beiden Tests bekommen ein eigenes Zeitlimit von 2 Minuten.

**Non-Goals:** Änderungen am Sync-Code, an den Folgen oder an anderen Tests. Keine Breaking Changes.

## Capabilities

### Modified Capabilities

- `agent-workflows`: neue Anforderung „Zeitlimit für Folgentests des Wassertags“.

## Impact

- `apps/mobile/test/data/sync/foreign_change_merge_test.dart`. Kein Produktcode, keine APIs, Datenmodelle oder Backend-Komponenten.
- Sicherheit: keine Auswirkungen.
