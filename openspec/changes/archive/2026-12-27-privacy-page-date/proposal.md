# Proposal: Stand der Datenschutzseite

## Why

`/datenschutz` zeigt „Stand: 25. Dezember 2026“, obwohl #1316 den Text am 27. Dezember 2026 geändert hat (#1319). Leser halten den Text für älter, als er ist.

## What Changes

- Die Seite nennt „Stand: 27. Dezember 2026“.
- Die Spec verlangt, dass das Datum der letzten inhaltlichen Änderung des Textes entspricht.

## Capabilities

### Modified Capabilities

- `ios-app`: neue Anforderung „Datenschutzseite nennt ihren Stand“.

## Impact

- `deploy/Caddyfile`, nur das Datum. Keine geänderte Datenverarbeitung, Privacy Manifeste nicht betroffen.
