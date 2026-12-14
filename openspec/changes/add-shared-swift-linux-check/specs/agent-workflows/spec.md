# Spec Delta

## ADDED Requirements

### Requirement: Linux-Prüfung des geteilten Watch-Swift-Codes
`scripts/check_shared_swift.sh` SHALL die fest gelisteten Foundation-only-Dateien aus `apps/mobile/ios/Shared/` mit ihren Tests, die nur `XCTest` und `Runner` importieren, in Docker (`swift:6.1`) als SwiftPM-Paket bauen und testen. Vor dem Docker-Lauf SHALL es die Listen gegen die Imports prüfen. Exit 0 bedeutet grün, 1 Kompilier- oder Testfehler, 2 Werkzeugfehler oder Listenabweichung. Es SHALL weder Container noch Temp-Verzeichnis zurücklassen.

#### Scenario: Grüner Lauf
- **GIVEN** die gelisteten Dateien kompilieren und alle Tests bestehen
- **WHEN** `scripts/check_shared_swift.sh` läuft
- **THEN** gibt es „Executed N tests, with 0 failures“ aus und endet mit Exit 0

#### Scenario: Typfehler
- **GIVEN** eine gelistete Shared-Datei enthält einen Typfehler
- **WHEN** das Skript läuft
- **THEN** nennt es den Compilerfehler mit Datei und Zeile und endet mit Exit 1

#### Scenario: Ohne Docker
- **GIVEN** `docker` fehlt im `PATH` oder der Daemon ist nicht erreichbar
- **WHEN** das Skript läuft
- **THEN** endet es mit Exit 2 und einer klaren Meldung

#### Scenario: Nicht gelistete Foundation-only-Datei
- **GIVEN** eine Datei in `apps/mobile/ios/Shared/` importiert nur `Foundation` und steht nicht in der Liste
- **WHEN** das Skript läuft
- **THEN** endet es ohne Docker-Lauf mit Exit 2 und dem Hinweis, die Datei in `SOURCES` aufzunehmen

#### Scenario: Gelistete Datei mit fremdem Import
- **GIVEN** eine gelistete Shared-Datei importiert zusätzlich `HealthKit`
- **WHEN** das Skript läuft
- **THEN** endet es ohne Docker-Lauf mit Exit 2 und nennt Datei und Modul
