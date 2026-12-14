## ADDED Requirements

### Requirement: Datenschutzseite nennt Betriebsprotokolle

Der Abschnitt „Wie lange Gainer Daten speichert“ auf `/datenschutz` MUST Betriebsprotokolle nennen: Warnungen, Fehler und je Anfrage Methode, Pfadvorlage, Status und Dauer ohne IP-Adresse, mögliche Konto-ID, Begrenzung auf dem Server, Auswertung auf eigenen Geräten des Betreibers über ein privates Netz mit Löschung nach 7 Tagen, kein Dritter. Die Aussage zum Zugriffsprotokoll MUST auf Protokolle mit IP-Adressen begrenzt sein.

#### Scenario: Betriebsprotokolle genannt

- **GIVEN** der Edge-Container läuft
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** enthält die Seite „Betriebsprotokolle“, „ohne IP-Adresse“, „Konto-ID“ und „nach 7 Tagen“
- **AND** sie enthält „kein Zugriffsprotokoll mit IP-Adressen“
