## Why

Ein Pull Request mit App-Änderungen wartete im Median 29 Minuten auf sein Ergebnis (40 Commits, Oktober und November 2026). Der macOS-Job brauchte davon 28 Minuten, knapp 10 davon für Format, Pigeon-Prüfung, Analyse und Flutter-Tests, die vor dem iOS-Build nacheinander liefen. Keiner dieser Schritte hängt von macOS ab, und die Flutter-Tests liefen zusätzlich auf Linux (Goldens, Coverage).

## What Changes

- Format, Pigeon-Prüfung und Analyse laufen in einem eigenen Linux-Job neben dem macOS-Job.
- Die Flutter-Tests ohne Goldens laufen in UTC auf Linux, aufgeteilt auf drei Shards. Ein Skript teilt die Testdateien auf und bricht ab, wenn die Shards nicht jede Datei genau einmal enthalten. Der Golden-Lauf in Europe/Berlin bleibt unverändert, beide Zeitzonen bleiben abgedeckt.
- Der macOS-Job löst nur noch die Pakete auf und prüft iOS-Build, XCTest und Screenshots.
- Signierter Build und TestFlight-Upload warten zusätzlich auf die Linux-Jobs.

## Impact

- CI: `.github/workflows/mobile.yml`, neue Composite Action `.github/actions/setup-flutter-linux`, `scripts/Verify-Mobile.ps1` (neue Phase `FlutterTests`), `apps/mobile/tool/test_shard.py`.
- Spec: ios-app (MODIFIED „Prüfung und Auslieferung“).
- Keine App-, Backend- oder Sync-Änderung.
