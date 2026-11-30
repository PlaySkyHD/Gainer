## REMOVED Requirements

### Requirement: Private Kernreise in der App

**Reason**: Der KI-Coach wird entfernt; die Anforderung erwähnte ihn.

**Migration**: Ersetzt durch „Private Kernreise in der iOS-App“ mit gleichem Inhalt ohne Coach.

## ADDED Requirements

### Requirement: Private Kernreise in der iOS-App

Die App MUST Zugang, Einladungsannahme, berechtigte Kontooperator-Funktionen, Körperziel und Check-ins, Übungskatalog, Pläne und Rhythmus, Krafttraining und Cardio, Ernährung mit Gerichten, Tagesvorlagen, Zielen, Suche, Barcode und Etikett sowie Statistik anbieten. Historische Trainings DÜRFEN durch spätere Änderungen an Plänen oder Übungen nicht verändert werden. Onlinepflichtige Funktionen MUST offline einen erklärten Zustand mit Retry statt erfundener Ergebnisse anzeigen.

#### Scenario: Plan nach dem Training ändern
- **GIVEN** ein aus dem Plan „Push“ gestartetes und beendetes Training
- **WHEN** der Nutzer den Plan „Push“ danach bearbeitet
- **THEN** zeigt das Training im Tagebuch weiterhin seine eigenen Übungen und Sätze

#### Scenario: Etikett-Scan ohne Verbindung
- **GIVEN** lokale Trackingdaten und keine Netzwerkverbindung
- **WHEN** der Nutzer ein Nährwertetikett scannen will
- **THEN** bleiben lokale Trackingfunktionen nutzbar und der Scan wird als online erforderlich mit Retry angezeigt

