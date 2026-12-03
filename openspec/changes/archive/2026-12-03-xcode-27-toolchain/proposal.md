# Proposal

## Why

App Store Connect meldet bei jedem TestFlight-Upload ITMS-90725: Gainer wird mit dem iOS-26.2-SDK gebaut. Ab April 2027 nimmt App Store Connect nur noch Builds mit dem iOS-27-SDK (Xcode 27 oder neuer) an. Ohne Umstellung sind danach weder TestFlight- noch App-Store-Uploads möglich (Issue #560).

## What Changes

- `apps/mobile/tool/toolchain.json` pinnt Xcode 27.1 und den GitHub-Runner `xcode-27`.
- Alle macOS-Jobs laufen auf `xcode-27`: `ios-simulator` und `signed-ipa` in `mobile.yml` sowie `inspect-pkcs12` in `ios-signing-diagnostics.yml`.
- README und Beta-Runbook nennen `xcode-27` / Xcode 27.1 als aktuelle Toolchain; historische Belege bleiben als historisch gekennzeichnet.
- Swift- oder Projektanpassungen nur, falls Simulator-Build oder XCTest mit Xcode 27.1 sonst brechen.

Non-Goals: kein Flutter-/Dart-Upgrade (3.47.7 bleibt), kein höheres Deployment-Target (iOS 17.0 bleibt), keine iOS-27-Features oder Designanpassungen, kein automatischer Konsistenz-Check zwischen `toolchain.json` und `runs-on`, kein TestFlight-Upload in diesem Lauf.

Security: Es werden keine Secrets angefasst. Der `main`-Schutz und das Environment `ios-beta` für Signieren und Diagnose bleiben unverändert. Auf dem neuen Image ist der Standard-`openssl` 4.1; Signier- und Diagnoseschritt bevorzugen bereits `brew --prefix openssl@3`.

Breaking Changes: keine für Nutzer. Builds brauchen künftig das Runner-Image `xcode-27`.

## Capabilities

### New Capabilities

Keine.

### Modified Capabilities

- `ios-app`: Neue Anforderung, dass CI und Auslieferung mit einer Xcode-Version bauen, deren iOS-SDK App Store Connect aktuell verlangt (iOS 27 SDK).

## Impact

- Betroffen: `.github/workflows/mobile.yml`, `.github/workflows/ios-signing-diagnostics.yml`, `apps/mobile/tool/toolchain.json`, `apps/mobile/README.md`, `apps/mobile/docs/ios-build-and-beta-runbook.md`.
- Nicht betroffen: Backend, APIs, Datenmodell, Migrationen, Offline/Sync, MCP-Tools, Linux-CI-Jobs.
- Einordnung: Betriebsvoraussetzung der privaten Kernjourney (Auslieferung über TestFlight).
