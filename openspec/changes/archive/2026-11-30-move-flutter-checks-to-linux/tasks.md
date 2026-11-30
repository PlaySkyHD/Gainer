## 1. CI

- [x] 1.1 Linux-Job für Format, Pigeon-Prüfung und Analyse (`Verify-Mobile.ps1 -Phase FlutterChecks`)
- [x] 1.2 Flutter-Tests ohne Goldens in UTC auf drei Linux-Shards, Aufteilung mit Vollständigkeitsprüfung (`tool/test_shard.py`)
- [x] 1.3 macOS-Job ohne Flutter-Checks, mit `flutter pub get --enforce-lockfile` vor dem iOS-Build
- [x] 1.4 Signierter Build wartet auf die Linux-Jobs

## 2. Prüfung

- [x] 2.1 `openspec validate --specs --strict`
