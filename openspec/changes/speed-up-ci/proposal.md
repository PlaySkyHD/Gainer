# Proposal: CI und Release beschleunigen

## Why

Gemessen an den letzten Läufen auf `main` (2026-12-09):

- Release (Backend-Deploy und TestFlight): 75 Minuten. Der Signier-Job wiederholte Format, Pigeon-Bindings, Analyse und alle Flutter-Tests auf macOS (23 Minuten), obwohl er auf `flutter-checks` und `flutter-tests` desselben Commits wartet. Ein separates `altool --validate-app` vor dem Upload kostete weitere 3 Minuten. Die Images `api` und `migrator` exportierten bei jedem Deploy 100 bis 120 Sekunden lang einen Layer-Cache, der wegen `COPY . .` vor Restore und Publish nie trifft.
- Mobile CI: 26 Minuten, fast nur der iOS-Simulator-Job. Der Simulator bootete neben dem Build und verlangsamte ihn von rund 3 auf 12 Minuten; danach baute `xcodebuild test` alles ein zweites Mal.
- SonarQube App: 17,5 Minuten, davon 15 Minuten ein einzelnes `flutter test --coverage`.

## What Changes

- iOS-Simulator-Job: Der Simulator-Boot startet im Hintergrund direkt nach der Xcode-Prüfung und überlappt mit SDK-Installation, Doctor und Build. `Verify-Mobile.ps1 -Phase IosBuild` baut App, Widget- und Watch-Erweiterung und Testbundle einmal mit `build-for-testing` für einen generischen Simulator; `-Phase NativeTests` führt sie mit `test-without-building` aus. Die Phase `SimulatorBoot` braucht nur noch Xcode. Der Schritt „Wait for the iOS Simulator boot“ zeigt das Boot-Log und scheitert bei einem fehlgeschlagenen Boot.
- Signierter Build: Statt aller Prüfphasen nur `flutter pub get --enforce-lockfile`; die Prüfjobs bleiben `needs`. Der Upload läuft ohne separates `--validate-app`.
- SonarQube App: Die Coverage-Tests laufen in vier parallelen Shards (`tool/test_shard.py`), `tool/merge_lcov.py` führt die Berichte vor dem Scan zusammen.
- Deploy: `api` und `migrator` ohne GitHub-Actions-Layer-Cache; `edge` und `backup` behalten ihn.
- `pr-delivery` nennt den neuen Schrittnamen für Boot-Fehler.

## Capabilities

### Modified Capabilities

- `ios-app`: neue Anforderung „Keine doppelten Builds und Prüfungen in der iOS-CI“: Der Simulator-Build entsteht einmal für XCTest, und der signierte Build wiederholt die Prüfungen nicht.
- `agent-workflows`: „Simulator-Infrastrukturfehler in pr-delivery“ nennt den Schritt „Wait for the iOS Simulator boot“.

## Impact

- `.github/workflows/mobile.yml`, `.github/workflows/sonar-app.yml`, `.github/workflows/deploy.yml`, `scripts/Verify-Mobile.ps1`, `apps/mobile/tool/merge_lcov.py` mit `tests/skills/test_merge_lcov.py`, `.agents/skills/pr-delivery/SKILL.md`, `apps/mobile/README.md`.
- Keine App-, Backend- oder Sync-Änderung. Signier-Secrets, Main-Prüfungen und Prüfumfang bleiben gleich.
