## ADDED Requirements

### Requirement: Datenschutzseite nennt Betriebsprotokolle

Der Abschnitt „Wie lange Gainer Daten speichert“ auf `/datenschutz` MUST Betriebsprotokolle nennen: Betriebsmeldungen, Warnungen, Fehler und je Anfrage Methode, Pfadvorlage, Status und Dauer ohne IP-Adresse, eine mögliche Konto-ID und die Begrenzung auf dem Server. Die Aussage zum Zugriffsprotokoll MUST auf Protokolle mit IP-Adressen begrenzt sein.

#### Scenario: Betriebsprotokolle genannt

- **GIVEN** der Edge-Container läuft
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** enthält die Seite „Betriebsprotokolle“, „Betriebsmeldungen“, „ohne IP-Adresse“ und „Konto-ID“
- **AND** sie enthält „kein Zugriffsprotokoll mit IP-Adressen“

### Requirement: Datenschutzseite nennt Auswertung und Frist der Betriebsprotokolle

Die Seite `/datenschutz` MUST nennen, dass der Betreiber Betriebsprotokolle auf eigenen Geräten über ein privates Netz auswertet, sie dort nach spätestens 8 Tagen löscht und an keinen Dritten gibt, und dass Einträge mit Konto-ID eine Kontolöschung bis dahin überdauern.

#### Scenario: Frist und Kontolöschung

- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** enthält die Seite „nach spätestens 8 Tagen“ und „Betriebsprotokolle mit dieser Kennung werden nach den Regeln oben gelöscht.“
