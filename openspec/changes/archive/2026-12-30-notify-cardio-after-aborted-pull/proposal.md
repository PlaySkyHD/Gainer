# Proposal: Offene Cardio-Listen folgen jedem übernommenen Serverstand

## Why

Bricht ein Sync nach den ersten Seiten ab, liegen die gezogenen Cardio-Einheiten lokal vor, offene Listen zeigen aber den alten Stand (#1351). Dasselbe gilt nach „Serverstand übernehmen“ und nach einem Gerätewechsel. Auch der nächste vollständige Sync holt die Meldung nicht nach, wenn er keine neue Seite bringt.

## What Changes

- Offene Ansichten mit Cardio-Einheiten laden nach jedem angewendeten Serverstand neu, auch nach einem abgebrochenen Pull, einem Konflikt mit „Serverstand übernehmen“ und einem Gerätewechsel.
- Je Sync-Lauf gibt es eine Meldung, auch wenn er keine neue Seite bringt.

**Non-Goals:** neues Verhalten der Listen, Änderungen an Protokoll, Speicher oder Oberfläche. Keine Breaking Changes.

## Capabilities

### Modified Capabilities

- `offline-sync`: neue Anforderung „Übernommene Cardio-Änderungen in offenen Ansichten“.

## Impact

- `AccountScope` in `apps/mobile/lib/data/services/auth/mobile_auth_controller.dart`. Keine APIs, Datenmodelle oder Backend-Komponenten.
- Sicherheit und Datenschutz: keine neuen Daten oder Empfänger; die Meldung bleibt im Konto, dessen Sync sie auslöst.
- Einordnung: Fehlerbehebung an der privaten Kernjourney.
