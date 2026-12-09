# Tasks

## 1. iOS-Simulator-Job

- [x] 1.1 `scripts/Verify-Mobile.ps1`: `IosBuild` schreibt mit `flutter build ios --simulator --debug --config-only` die Konfiguration und baut mit `xcodebuild build-for-testing` (generischer Simulator, `ARCHS=arm64`) nach `artifacts/mobile/ios-derived-data`; Watch- und Widget-Prüfung lesen dort. `NativeTests` nutzt `test-without-building` und scheitert ohne gebautes Testbundle. `SimulatorBoot` prüft nur Xcode (`Assert-PinnedXcode`). Reihenfolge in `All`: Build vor Boot.
- [x] 1.2 `.github/workflows/mobile.yml`: Schritt „Start booting the iOS 17+ Simulator in the background“ nach der Xcode-Prüfung, Schritt „Wait for the iOS Simulator boot“ nach dem Build mit Log und Exit-Code.

## 2. Signierter Build und Upload

- [x] 2.1 `signed-ipa` ersetzt den Aufruf von `Verify-Mobile.ps1` ohne Phase durch `flutter pub get --enforce-lockfile`; `needs` bleibt unverändert.
- [x] 2.2 Upload nur mit `altool --upload-app`, ohne separates `--validate-app`; die Prüfung auf `ERROR:` bleibt.

## 3. SonarQube App

- [x] 3.1 `.github/workflows/sonar-app.yml`: Job `tests` mit vier Shards (`tool/test_shard.py`) und Coverage-Artefakten, Job „App analysis“ führt sie mit `tool/merge_lcov.py` zusammen und scannt.
- [x] 3.2 `apps/mobile/tool/merge_lcov.py` mit Tests in `tests/skills/test_merge_lcov.py`.

## 4. Deploy

- [x] 4.1 `.github/workflows/deploy.yml`: `api` und `migrator` ohne `cache-from`/`cache-to`, `edge` und `backup` mit GitHub-Actions-Cache.

## 5. Texte

- [x] 5.1 `.agents/skills/pr-delivery/SKILL.md` nennt „Wait for the iOS Simulator boot“; `apps/mobile/README.md` beschreibt Hintergrund-Boot, einen Build und die Coverage-Shards.

## 6. Prüfungen

- [x] 6.1 `python3 -m unittest discover -s tests/skills -p 'test_*.py'` und `python3 scripts/check_skill_layers.py` sind grün; actionlint meldet für die geänderten Workflows nichts Neues.
- [ ] 6.2 Mobile CI, SonarQube App und CI sind am PR grün; Laufzeiten gegenüber den Läufen vom 2026-12-09 auf `main` im PR belegt.
- [ ] 6.3 `tools/openspec/node_modules/.bin/openspec validate speed-up-ci --strict` ist grün.

## Workflow follow-up

- Change archivieren (`openspec archive speed-up-ci -y`) und `openspec validate --specs --strict` ausführen. Der erste Release nach dem Merge belegt den signierten Pfad, der an einem PR nicht läuft.
