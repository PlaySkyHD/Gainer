## MODIFIED Requirements

### Requirement: Widget und Shortcuts als kontrollierte Einstiege

Die App MUST Home-Screen-Widgets (klein und mittel) für „Training öffnen“ und „Check-in öffnen“ und Kurzbefehle für „Training öffnen“, „Check-in öffnen“ und „Ernährung öffnen“ bereitstellen. Systemoberflächen DÜRFEN weder Passwörter/Sitzungstoken noch komplette Fitnessdaten speichern und keine fachliche Mutation ohne In-App-Bestätigung ausführen. Veraltete, abgemeldete oder kontoübergreifende Einstiege MUST sicher in den aktuellen Zugangspfad führen. „Check-in öffnen“ SHALL das Formular von heute öffnen, wenn heute noch kein Check-in gesichert ist und kein anderes Sheet offen ist, sonst nur den Check-in-Tab; gespeichert wird erst mit „Sichern“. Beim Kaltstart wartet der Einstieg auf das erste Laden und gilt genau einmal.

#### Scenario: Widget nach Kontowechsel
- **GIVEN** ein Widget wurde unter Konto A eingerichtet
- **WHEN** Konto B aktiv wird und das Widget geöffnet wird
- **THEN** werden keine A-Daten angezeigt und der Einstieg löst keine Aktion für A aus

#### Scenario: Shortcut ohne aktive Sitzung
- **GIVEN** ein Shortcut und keine gültige Sitzung
- **WHEN** der Nutzer den Shortcut ausführt
- **THEN** öffnet sich die App mit dem passenden Zugangspfad und führt keine versteckte Mutation aus

#### Scenario: Morgens über das Widget wiegen
- **GIVEN** heute gibt es noch keinen Check-in
- **WHEN** der Nutzer das Widget „Check-in öffnen“ tippt
- **THEN** öffnet die App das Check-in-Formular von heute, ohne etwas zu speichern

#### Scenario: Check-in schon erfasst
- **GIVEN** heute ist bereits ein Check-in gesichert
- **WHEN** der Nutzer den Kurzbefehl „Check-in öffnen“ ausführt
- **THEN** öffnet sich nur der Check-in-Tab
