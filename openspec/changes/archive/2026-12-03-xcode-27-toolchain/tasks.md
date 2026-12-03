# Tasks

## 1. Toolchain und Workflows

- [x] 1.1 `apps/mobile/tool/toolchain.json` auf `xcode.version = "27.1"` und `xcode.runner = "xcode-27"` setzen; Prüfung: JSON parsebar, Werte per `python3 -c` gelesen.
- [x] 1.2 `runs-on` von `ios-simulator` und `signed-ipa` (`mobile.yml`) sowie `inspect-pkcs12` (`ios-signing-diagnostics.yml`) auf `xcode-27` setzen; Prüfung: `git grep -n "macos-15" -- .github` ohne Treffer.

- [x] 1.3 Zeitlimits von Build- und XCTest-Schritt (12 → 20 Minuten) und Job `ios-simulator` (45 → 60 Minuten) an das langsamere Image anpassen; Prüfung: erster PR-Lauf brach den erfolgreichen Build nach 12 Minuten ab (Run 47142661361), der nächste Lauf bleibt innerhalb der Limits.

## 2. Dokumentation

- [x] 2.1 `apps/mobile/README.md` und `apps/mobile/docs/ios-build-and-beta-runbook.md` auf `xcode-27` / Xcode 27.1 aktualisieren, historische Belege als historisch kennzeichnen; Prüfung: `git grep -n "macos-15\|26\.3" -- apps/mobile/README.md apps/mobile/docs` nur noch in historischem Kontext.

## 3. CI-Nachweis

- [x] 3.1 PR-Lauf: Job „iOS Simulator build and XCTest“ grün; Log zeigt `Xcode 27.1` und SDK `iphoneos27.1`. Swift-/Projektfehler durch das neue SDK minimal beheben (`python3 scripts/check_ios_sources.py`, falls Swift betroffen). Beleg: Run 47147277576, Xcode 27.1, `iphoneos27.1`, 58 Tests ohne Fehler; keine Swift-Änderung nötig.
- [x] 3.2 Linux-Jobs (Format, Analyse, Flutter-Tests) im selben Lauf grün und unverändert.
