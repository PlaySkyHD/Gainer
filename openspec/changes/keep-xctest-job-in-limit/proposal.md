# Proposal

## Why

Der Job „iOS Simulator XCTest“ in `.github/workflows/mobile.yml` lief in 7 von 40 Versuchen (16. bis 26.12.2026) ins 12-Minuten-Limit, ohne dass ein Test fehlschlug. `main` steht danach auf „cancelled“, und PRs mit nativem Code sind ohne Neustart nicht mergebar (Issue #1207). Drei Ursachen sind belegt: Der Job wartet bis zu 337 s in der eigenen Laufzeit auf den Build, er lädt die Testprodukte erst auf dem nach dem Boot ausgelasteten Runner, und das Aufräumen des Runners prüft am Ende die Prozesse des noch gebooteten Simulators einzeln (bis zu 150 s).

## What Changes

- `ios-simulator` startet über `needs: ios-build` erst nach erfolgreichem Build; der Schritt „Wait for the iOS Simulator build“ entfällt. Scheitert der Build, wird der Job übersprungen.
- „Download the built app and tests“ läuft vor „Boot iOS 17+ Simulator“.
- Neuer letzter Schritt „Shut down the iOS Simulator“ (`xcrun simctl shutdown all`), der auch nach Fehlern läuft und das Ergebnis nicht verändert.
- Kommentare in `mobile.yml`, `scripts/Verify-Mobile.ps1` und der Absatz zu den zwei Runnern in `apps/mobile/README.md` beschreiben den neuen Ablauf.

Non-Goals: Kein höheres Limit, keine gestrichenen oder übersprungenen Tests, kein anderer Runner, keine Änderung an den Regeln zum Job-Limit in `pr-delivery` und `merge-gate.md`. Keine Breaking Changes, keine Security-Auswirkungen, keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Zuordnung: CI und Agent-Entwicklungsumgebung, nicht Teil der Produkt-Kernjourney.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `ios-app`: „Keine doppelten Builds und Prüfungen in der iOS-CI“ verlangt nicht mehr den Boot während des Builds, sondern den Start nach erfolgreichem Build (MODIFIED).
- `agent-workflows`: neue Anforderung „Ablauf des iOS-Simulator-Jobs im Job-Limit“ (ADDED).

## Impact

- `.github/workflows/mobile.yml` (Job `ios-simulator`, Kommentar an `ios-build`)
- `scripts/Verify-Mobile.ps1` (zwei Kommentare), `apps/mobile/README.md`
- Der Gesamtlauf bei nativen Änderungen, Release und TestFlight-Auffrischung wird voraussichtlich um etwa 5 Minuten länger, weil Build und Boot nacheinander laufen.
