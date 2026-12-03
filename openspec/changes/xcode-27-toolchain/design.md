# Design

## Context

Die Xcode-Auswahl liest `xcode.version` aus `apps/mobile/tool/toolchain.json` und erwartet `/Applications/Xcode_<version>.app`; sie bricht ab, wenn die Version fehlt. Das Feld `xcode.runner` dokumentiert den Runner, wird aber nicht gelesen; die Runner stehen fest in den Workflows (`macos-15`). Auf `macos-15` und `macos-26` gibt es kein Xcode 27. GitHub stellt seit 2026-10-15 das Image `xcode-27` bereit (macOS 27, Xcode 27.0/27.1/27.2, Default 27.1). Die Simulator-Auswahl in `scripts/Verify-Mobile.ps1` ermittelt Runtime und Gerät dynamisch aus der gewählten Xcode-Installation.

## Goals / Non-Goals

**Goals:**
- Alle iOS-Builds mit dem iOS-27-SDK, damit Uploads nach April 2027 weiter angenommen werden.
- Ein Runner-Image für alle macOS-Jobs, damit Simulator-CI, Signieren und Diagnose dieselbe Umgebung abbilden.

**Non-Goals:**
- Flutter-Upgrade, Deployment-Target, iOS-27-Design, automatischer Runner-Konsistenz-Check.

## Decisions

- **Xcode 27.1 auf `xcode-27`.** Default des Images, kein Beta-Build, erfüllt Apples Vorgabe. 27.2 wäre zulässig, ist aber erst kurz auf dem Image; ein späteres Anheben ist ein eigenes Thema. Verworfen: `macos-26` (kein Xcode 27), Selbstinstallation über `xcodes` (langsam, Apple-ID nötig), `xcode-27-xlarge` (kostenpflichtig).
- **Diagnose-Workflow mitziehen.** Er prüft den P12-Import in einen Keychain und soll dieselbe macOS-Version wie `signed-ipa` abbilden.
- **Flutter 3.47.7 bleibt.** Die 3.47-Linie enthält die bekannten Xcode-27-Korrekturen. Bricht der Build nachweislich an Flutter, wird nachgefragt statt still aktualisiert.
- **Zeitlimits an das langsamere Image anpassen.** Im ersten PR-Lauf auf `xcode-27` war der Simulator-Build erfolgreich, brauchte aber 728 s statt 267–434 s auf `macos-15`; jeder Teilschritt war langsamer (PowerShell-Start 90 s statt 27 s, Vorbereitung 291 s statt 96 s, Xcode-Build 287 s statt 179 s). Der Schritt überschritt damit sein Limit von 12 Minuten. Build- und XCTest-Schritt erhalten 20 Minuten, der Job 60 statt 45 Minuten. Das Skript setzt für diese Befehle keine eigenen Limits.
- **Keine Codeänderung an der Xcode-Auswahl.** Ein Versionswechsel in `toolchain.json` genügt; die vorhandene Prüfung belegt die Version im Log.

## Risks / Trade-offs

- [Langsameres Image verlängert die CI-Dauer] → längere Zeitlimits statt Abbruch; ein hängender Build fällt weiterhin spätestens nach 20 Minuten auf.

- [Neues SDK bricht Swift-Code der App oder Widget-Extension] → PR-Lauf des Simulator-Jobs; nur build- oder testbrechende Fehler minimal beheben.
- [OpenSSL 4.1 als Standard auf dem Image] → Signieren und Diagnose bevorzugen bereits `openssl@3`; die P12-Normalisierung bleibt unverändert.
- [Signierpfad wird erst nach Merge auf `main` belegt] → manueller TestFlight-Lauf als Abnahme nach Merge (Issue-AC 7).
- [Image-Label oder Xcode-Pfad ändern sich] → die Xcode-Auswahl schlägt mit klarer Fehlermeldung fehl.
