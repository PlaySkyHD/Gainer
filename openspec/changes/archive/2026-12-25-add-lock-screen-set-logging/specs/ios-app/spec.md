## MODIFIED Requirements

### Requirement: Widget und Shortcuts als kontrollierte Einstiege

Die App MUST Home-Screen-Widgets (klein und mittel) für „Training öffnen“ und „Check-in öffnen“ und Kurzbefehle für „Training öffnen“, „Check-in öffnen“ und „Ernährung öffnen“ bereitstellen. Systemoberflächen DÜRFEN weder Passwörter/Sitzungstoken noch komplette Fitnessdaten speichern und außer „Satz auf dem Sperrbildschirm abhaken“ keine fachliche Mutation ohne In-App-Bestätigung ausführen. Veraltete, abgemeldete oder kontoübergreifende Einstiege MUST sicher in den Zugangspfad führen.

#### Scenario: Widget nach Kontowechsel
- **GIVEN** ein Widget wurde unter Konto A eingerichtet
- **WHEN** Konto B aktiv wird und das Widget geöffnet wird
- **THEN** werden keine A-Daten angezeigt und der Einstieg löst keine Aktion für A aus

#### Scenario: Shortcut ohne aktive Sitzung
- **GIVEN** ein Shortcut und keine gültige Sitzung
- **WHEN** der Nutzer den Shortcut ausführt
- **THEN** öffnet sich die App mit dem passenden Zugangspfad und führt keine versteckte Mutation aus

#### Scenario: Ausnahme nur für den gezeigten Satz
- **GIVEN** ein aktives Training und ein iPhone am Sperrbildschirm
- **WHEN** der Nutzer Widgets, Kurzbefehle und die Live-Aktivität bedient
- **THEN** ändert nur „Satz erledigt“ der Live-Aktivität Trainingsdaten, und zwar nur den gezeigten Satz
