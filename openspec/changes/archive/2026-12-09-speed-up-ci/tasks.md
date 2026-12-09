# Tasks

## 1. iOS-Simulator-Job

- [x] 1.1 `scripts/Verify-Mobile.ps1`: `IosBuild` schreibt mit `flutter build ios --simulator --debug --config-only` die Konfiguration und baut mit `xcodebuild build-for-testing` (generischer Simulator, `ARCHS=arm64`) nach `artifacts/mobile/ios-derived-data`; Watch- und Widget-Prüfung lesen dort. `NativeTests` führt die neueste `.xctestrun` mit `test-without-building` aus und scheitert ohne gebautes Testbundle. `SimulatorBoot`, `SimulatorReady` und `NativeTests` prüfen nur Xcode (`Assert-PinnedXcode`). Reihenfolge in `All`: Build vor Boot.
- [x] 1.2 `.github/workflows/mobile.yml`: Job `ios-build` baut und lädt `Build/Products` als tar-Artefakt `ios-test-products` hoch. Job `ios-simulator` bootet im Vordergrund, wartet über die Jobs-API (`filter=latest`) auf `ios-build`, scheitert sofort bei dessen Fehlschlag, lädt das Artefakt und führt XCTest aus. `signed-ipa` braucht beide Jobs.
- [x] 1.3 `release.yml` und `testflight-refresh.yml` geben Mobile CI `actions: read`; `tests/skills/test_release_workflow.py` prüft Rechte und `needs`.

## 2. Signierter Build und Upload

- [x] 2.1 `signed-ipa` ersetzt den Aufruf von `Verify-Mobile.ps1` ohne Phase durch `flutter pub get --enforce-lockfile`; `needs` bleibt unverändert.
- [x] 2.2 Upload nur mit `altool --upload-app`, ohne separates `--validate-app`; die Prüfung auf `ERROR:` bleibt.

## 3. SonarQube App

- [x] 3.1 `.github/workflows/sonar-app.yml`: Job `tests` mit vier Shards (`tool/test_shard.py`) und Coverage-Artefakten, Job „App analysis“ führt sie mit `tool/merge_lcov.py` zusammen und scannt.
- [x] 3.2 `apps/mobile/tool/merge_lcov.py` mit Tests in `tests/skills/test_merge_lcov.py`.

## 4. Deploy

- [x] 4.1 `.github/workflows/deploy.yml`: `api` und `migrator` ohne `cache-from`/`cache-to`, `edge` und `backup` mit GitHub-Actions-Cache.

## 5. Texte

- [x] 5.1 `apps/mobile/README.md` beschreibt die zwei Runner, einen Build und die Coverage-Shards. Der Schritt „Boot iOS 17+ Simulator“ behält seinen Namen, `pr-delivery` bleibt unverändert.

## 6. Prüfungen

- [x] 6.1 `python3 -m unittest discover -s tests/skills -p 'test_*.py'` und `python3 scripts/check_skill_layers.py` sind grün; actionlint meldet für die geänderten Workflows nichts Neues.
- [x] 6.2 Mobile CI, SonarQube App und CI sind am PR grün; Laufzeiten gegenüber den Läufen vom 2026-12-09 auf `main` im PR belegt: Mobile CI 26,3 → 12,5 min (48298551594 → 48330407177), SonarQube App 17,5 → 7,4 min (main 48335036015: 17,9 min; PR 48330407455).
- [x] 6.3 `tools/openspec/node_modules/.bin/openspec validate speed-up-ci --strict` ist grün.

## Workflow follow-up

- Change archivieren (`openspec archive speed-up-ci -y`) und `openspec validate --specs --strict` ausführen. Der erste Release nach dem Merge belegt den signierten Pfad, der an einem PR nicht läuft.
