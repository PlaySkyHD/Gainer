# Tasks

## 1. Toolchain und Workflows

- [x] 1.1 `apps/mobile/tool/toolchain.json` auf `xcode.version = "27.1"` und `xcode.runner = "xcode-27"` setzen; Prüfung: JSON parsebar, Werte per `python3 -c` gelesen.
- [x] 1.2 `runs-on` von `ios-simulator` und `signed-ipa` (`mobile.yml`) sowie `inspect-pkcs12` (`ios-signing-diagnostics.yml`) auf `xcode-27` setzen; Prüfung: `git grep -n "macos-15" -- .github` ohne Treffer.

## 2. Dokumentation

- [x] 2.1 `apps/mobile/README.md` und `apps/mobile/docs/ios-build-and-beta-runbook.md` auf `xcode-27` / Xcode 27.1 aktualisieren, historische Belege als historisch kennzeichnen; Prüfung: `git grep -n "macos-15\|26\.3" -- apps/mobile/README.md apps/mobile/docs` nur noch in historischem Kontext.

## 3. CI-Nachweis

- [ ] 3.1 PR-Lauf: Job „iOS Simulator build and XCTest“ grün; Log zeigt `Xcode 27.1` und SDK `iphoneos27.1`. Swift-/Projektfehler durch das neue SDK minimal beheben (`python3 scripts/check_ios_sources.py`, falls Swift betroffen).
- [ ] 3.2 Linux-Jobs (Format, Analyse, Flutter-Tests) im selben Lauf grün und unverändert.
