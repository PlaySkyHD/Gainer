# Proposal: CI und Release beschleunigen

## Why

Gemessen an den letzten Läufen auf `main` (2026-12-09):

- Release (Backend-Deploy und TestFlight): 75 Minuten. Der Signier-Job wiederholte Format, Pigeon-Bindings, Analyse und alle Flutter-Tests auf macOS (23 Minuten), obwohl er auf `flutter-checks` und `flutter-tests` desselben Commits wartet. Ein separates `altool --validate-app` vor dem Upload kostete weitere 3 Minuten. Die Images `api` und `migrator` exportierten bei jedem Deploy 100 bis 120 Sekunden lang einen Layer-Cache, der wegen `COPY . .` vor Restore und Publish nie trifft.
- Mobile CI: 26 Minuten, fast nur der iOS-Simulator-Job. Ein neu angelegter Simulator hält den Runner mit drei Kernen nach dem ersten Boot mehrere Minuten beschäftigt: Der App-Build daneben dauerte 13,5 statt 6 Minuten, danach baute `xcodebuild test` alles ein zweites Mal. Ein Versuch mit Boot im Hintergrund desselben Runners (PR #801, Lauf 48323504068) verlangsamte stattdessen SDK-Download und Entpacken von 2,5 auf 12 Minuten und überschritt das Boot-Budget.
- SonarQube App: 17,5 Minuten, davon 15 Minuten ein einzelnes `flutter test --coverage`.

## What Changes

- iOS: Build und XCTest laufen auf zwei Runnern. Job `ios-build` („iOS Simulator build“) baut mit `Verify-Mobile.ps1 -Phase IosBuild` App, Widget- und Watch-Erweiterung und Testbundle einmal mit `build-for-testing` für einen generischen Simulator und lädt die Produkte als Artefakt hoch. Job `ios-simulator` („iOS Simulator XCTest“) bootet gleichzeitig den Simulator, wartet auf `ios-build` desselben Laufs, lädt die Produkte und führt sie mit `test-without-building -xctestrun` aus. Die Phasen `SimulatorBoot`, `SimulatorReady` und `NativeTests` brauchen nur Xcode, kein Flutter-SDK. Der XCTest-Job liest dafür die Jobs und Artefakte des Laufs (`actions: read`); Release und TestFlight-Auffrischung geben dieses Recht an Mobile CI weiter.
- Signierter Build: Statt aller Prüfphasen nur `flutter pub get --enforce-lockfile`; die Prüfjobs bleiben `needs`. Der Upload läuft ohne separates `--validate-app`.
- SonarQube App: Die Coverage-Tests laufen in vier parallelen Shards (`tool/test_shard.py`), `tool/merge_lcov.py` führt die Berichte vor dem Scan zusammen.
- Deploy: `api` und `migrator` ohne GitHub-Actions-Layer-Cache; `edge` und `backup` behalten ihn.

## Capabilities

### Modified Capabilities

- `ios-app`: neue Anforderung „Keine doppelten Builds und Prüfungen in der iOS-CI“: Der Simulator-Build entsteht einmal auf einem eigenen Runner, XCTest läuft ohne zweiten Build, und der signierte Build wiederholt die Prüfungen nicht. „Xcode-Version für App Store Connect“ nennt den Job „iOS Simulator build“.

## Impact

- `.github/workflows/mobile.yml`, `.github/workflows/release.yml`, `.github/workflows/testflight-refresh.yml`, `.github/workflows/sonar-app.yml`, `.github/workflows/deploy.yml`, `scripts/Verify-Mobile.ps1`, `apps/mobile/tool/merge_lcov.py` mit `tests/skills/test_merge_lcov.py`, `tests/skills/test_release_workflow.py`, `apps/mobile/README.md`.
- Mobile CI belegt pro Lauf einen zweiten macOS-Runner; für das öffentliche Repository kostet das keine Minuten, zählt aber gegen die Zahl gleichzeitiger macOS-Jobs.
- Keine App-, Backend- oder Sync-Änderung. Signier-Secrets, Main-Prüfungen und Prüfumfang bleiben gleich.
