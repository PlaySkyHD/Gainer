# Proposal

## Why

Der Jahresrückblick ist ab dem 1. Januar verfügbar, aber nur wer die App im Januar von selbst öffnet, erfährt davon (#1366).

## What Changes

- Vierte Erinnerung „Jahresrückblick“ unter „Mehr › Erinnerungen“: „Dein 2026 ist fertig“, am 1. Januar um 11:00 Ortszeit, Uhrzeit einstellbar.
- Anders als die übrigen ist sie anfangs an. Sie kommt nur mit bereits erteilter iOS-Erlaubnis; die App fragt dafür nicht von selbst.
- Sie kommt einmal je Jahr. Wer die App erst später im Januar öffnet, bekommt sie zur nächsten eingestellten Uhrzeit, solange der Rückblick nicht geöffnet oder ausgeblendet wurde.
- Antippen öffnet den Rückblick über der Übersicht von heute.

Non-Goals: Push über einen Server (APNs), Mitteilungen zu anderen Rückblicken, Änderungen an den Karten, MCP-Tool (Geräte-Einstellung ohne Sync).

Security: Die Mitteilung entsteht auf dem Gerät aus der lokalen Datenbank des angemeldeten Kontos und nennt nur das Jahr. Einstellung und Merker liegen je Konto auf dem Gerät. Abmelden und Kontowechsel entfernen sie wie die übrigen. Kein neuer Empfänger, keine neue Datenkategorie; Datenschutzseite und Privacy Manifeste bleiben unverändert. Keine Breaking Changes.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities
- `reminders`: Standard der neuen Erinnerung, Anlass und Nachholen, Höchstzahl 30.
- `ios-app`: Ziel „Jahresrückblick“ beim Antippen einer Mitteilung.

## Impact

`apps/mobile`: Erinnerungsmodell, Planer, Repository und Scheduler, `YearReviewSource`, native Ziele (`GainerRoute`, `NativeAppRoute`), Shell und Seite „Erinnerungen“. Kein Backend, keine Migration.
