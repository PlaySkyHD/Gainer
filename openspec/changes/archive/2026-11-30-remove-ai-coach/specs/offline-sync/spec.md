## REMOVED Requirements

### Requirement: Offline verfügbare Kernreise

**Reason**: Der KI-Coach wird entfernt; die Anforderung erwähnte ihn.

**Migration**: Ersetzt durch „Offline nutzbare Kernreise“ mit gleichem Inhalt ohne Coach.

## ADDED Requirements

### Requirement: Offline nutzbare Kernreise

Die Anwendung MUST nach einem erfolgreichen Online-Start die lokal vorhandenen Check-ins, Ziele, Übungen, Pläne, Rhythmus, laufenden Trainings, Vorwerte, Trainingshistorie, Cardio-Einheiten und Ernährungsdaten ohne Netzwerkverbindung lesbar machen und erlaubte Trackingänderungen offline annehmen. Online-Funktionen MUST offline eindeutig als nicht verfügbar gekennzeichnet werden.

#### Scenario: Training ohne Verbindung

- **GIVEN** die benötigten Nutzerdaten wurden zuvor lokal gespeichert
- **WHEN** der Nutzer die App ohne Netzverbindung öffnet
- **THEN** kann er die lokale Kernreise verwenden und sieht den Offline-Zustand

#### Scenario: KI-Schätzung offline öffnen

- **GIVEN** das Gerät besitzt keine Netzverbindung
- **WHEN** der Nutzer eine KI-Schätzung einer Mahlzeit anfordert
- **THEN** wird die Anfrage nicht vorgetäuscht, sondern als online erforderliche Funktion mit Retry-Möglichkeit angezeigt

