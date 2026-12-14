# Design

## Context

Siehe proposal.md. Belegt im Refinement von #902 auf aarch64: Ein Paket mit Target `Runner` (drei Shared-Dateien) und Test-Target `RunnerTests` (zwei Testdateien, `swift-tools-version:5.9`) läuft im Image `swift:6.1` mit 66 Tests grün; ein eingebauter Typfehler endet mit Exit 1. SwiftPM schreibt `.build` ins Paket, daher wird der read-only gemountete Baum im Container kopiert.

Heute importieren nur `GainerWatchContracts.swift`, `GainerWatchScreen.swift` und `GainerWatchSetDraft.swift` ausschließlich Foundation, und nur `WatchScreenTests.swift` und `WatchSetDraftTests.swift` ausschließlich `XCTest` und `Runner`.

## Goals / Non-Goals

**Goals:**
- Ein Aufruf typprüft und testet den Foundation-only-Code samt Tests lokal, ohne dass Agents ein eigenes Paket bauen.
- Vergessene neue Dateien dieser Art fallen ohne Docker-Lauf auf.

**Non-Goals:**
- Pigeon-Typen (`MobilePlatformApi.g.swift` hat unter Linux `#error("Unsupported platform.")`), UIKit, HealthKit, WatchKit; dafür bleibt die CI.
- Kein CI-Job: „iOS Simulator XCTest“ führt dieselben Tests schon verbindlich aus; ein Linux-Job kostete nur den Image-Pull.

## Decisions

- **Feste Listen mit Abweichungsprüfung** statt automatischer Erkennung: Der Umfang steht sichtbar im Skript; die Import-Prüfung fängt vergessene Dateien und neue fremde Imports ab (Exit 2). Als Import zählt jede Zeile mit `import` nach beliebig vielen Attributen (`@testable`, `@preconcurrency`, `@_spi(X)`) und Zugriffsmodifizierern (`internal`, `public` …); das Modul ist das letzte Wort vor einem Punkt oder dem Zeilenende.
- **Docker mit Tag `swift:6.1`** statt lokaler Toolchain: liefert auf jedem Rechner mit Docker dieselbe Version, ohne Installation. Kein Digest-Pin, wie bei den übrigen Docker-Skripten des Repos.
- **Exit-Codes nach Containerstatus:** 0 grün; 125, 126, 127 und ≥ 128 (Docker-Fehler, Image-Pull, Signal) ergeben Exit 2; jeder andere Wert ist ein Fehler von `swift test` und ergibt Exit 1 mit `error:`-Zeilen, fehlgeschlagenen Testfällen und den letzten 40 Logzeilen.
- **Aufräumen:** Paket in `mktemp -d "${TMPDIR:-/tmp}/gainer-swift.XXXXXX"` mit `trap … EXIT`, Container mit `--rm` und `--network none` (das Paket hat keine Abhängigkeiten; den Image-Pull erledigt der Daemon).
- **Testbarkeit ohne Docker:** Das Skript leitet das Repo aus seinem Ort ab; der Python-Test kopiert es samt Fixture-Dateien in einen Temp-Baum und prüft Listen- und Werkzeugfehler (Exit 2) ohne Docker. Grün- und Typfehler-Lauf belegt der manuelle Akzeptanzlauf.
- **ios-app-Satz:** Das Refinement schlug „Die App und ihre Erweiterungen werden nur in der CI gebaut; `scripts/check_shared_swift.sh` prüft …“ vor. Die Anforderung hat schon 499 Zeichen; die Grenze ist 500. Deshalb lautet der Satz „Die App-Targets baut nur die CI.“, und die lokale Prüfung steht in der neuen Anforderung von `agent-workflows`.

## Risks / Trade-offs

- [Tag `swift:6.1` ändert sich] → nur lokale Vorprüfung; die CI auf macOS bleibt maßgeblich.
- [Linux-Foundation weicht von Apple-Foundation ab] → ein Unterschied zeigt sich höchstens als Fehlalarm lokal; die CI bleibt der Beleg.
- [Erster Lauf lädt rund 1 GB Image] → einmalig; Meldung bei Pull-Fehler mit Exit 2.
