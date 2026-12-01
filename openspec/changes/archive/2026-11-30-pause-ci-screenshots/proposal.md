## Why

Der Screenshot-Job auf macOS scheiterte in den letzten Läufen auch auf `main` an Simulator-Hängern, die nichts mit der App zu tun haben: `flutter drive` verpasste die VM-Service-Adresse (6 von 40 Läufen brauchten den eingebauten zweiten Versuch, mehrere Läufe scheiterten an beiden), zuletzt hing `simctl terminate` 20 s vor dem ersten Versuch. Der Betreiber hat entschieden, die Aufnahme vorerst aus der CI zu nehmen.

## What Changes

- Die CI nimmt keine fixture-basierten Screenshots mehr auf; der macOS-Job prüft iOS-Simulator-Build und XCTest-Suite.
- Die Phase `UiCapture` bleibt in `scripts/Verify-Mobile.ps1`, damit die Aufnahme als eigener Job zurückkommen kann, sobald die Hänger behoben sind.

## Impact

- CI: `.github/workflows/mobile.yml` (Job „iOS Simulator build and XCTest“ ohne Matrix).
- Spec: ios-app (MODIFIED „Prüfung und Auslieferung“).
- Doku: `apps/mobile/README.md`, `docs/agent-lessons-learned.md`.
