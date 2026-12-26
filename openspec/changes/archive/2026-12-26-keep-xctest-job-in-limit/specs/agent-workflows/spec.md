## ADDED Requirements

### Requirement: Ablauf des iOS-Simulator-Jobs im Job-Limit
Der Job „iOS Simulator XCTest“ in `mobile.yml` SHALL nicht in seiner eigenen Laufzeit auf andere Jobs warten; vom Build SHALL er über `needs` abhängen. Er SHALL die gebauten Produkte vor dem Simulator-Boot laden und den Simulator nach dem Upload der Testdiagnose herunterfahren, auch wenn ein Schritt davor scheitert. Ein Fehler beim Herunterfahren SHALL das Ergebnis des Jobs nicht ändern.

#### Scenario: Langsamer Build
- **GIVEN** der Job „iOS Simulator build“ braucht 8 Minuten
- **WHEN** ein PR mit nativen Änderungen läuft
- **THEN** startet der XCTest-Job danach, und keine Minute des Builds zählt gegen sein Limit von 12 Minuten

#### Scenario: Neustart nur des XCTest-Jobs
- **GIVEN** der Build desselben Laufs war erfolgreich und sein Artefakt ist noch vorhanden
- **WHEN** nur „iOS Simulator XCTest“ neu startet
- **THEN** lädt der Job die vorhandenen Produkte und führt die Tests ohne neuen Build aus

#### Scenario: Herunterfahren scheitert
- **GIVEN** die XCTest-Suite war erfolgreich
- **WHEN** der Schritt „Shut down the iOS Simulator“ scheitert oder sein Zeitlimit erreicht
- **THEN** bleibt der Job grün
