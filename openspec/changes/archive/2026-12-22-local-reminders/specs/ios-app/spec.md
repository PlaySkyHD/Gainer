## ADDED Requirements

### Requirement: Mitteilung öffnet den passenden Bereich

Tippt der Nutzer auf eine Erinnerung, SHALL die App nach Prüfung der Sitzung Training, das Check-in-Formular von heute oder die Übersicht von heute öffnen und dabei nichts speichern. Ein laufendes Training MUST aktiv bleiben.

#### Scenario: Wochenrückschau antippen
- **GIVEN** ein angemeldetes Konto und eine zugestellte Erinnerung an die Wochenrückschau
- **WHEN** der Nutzer sie bei beendeter oder geöffneter App antippt
- **THEN** schließen sich offene Vollbilder und die Übersicht zeigt heute

#### Scenario: Ohne Sitzung
- **GIVEN** kein Konto ist angemeldet
- **WHEN** der Nutzer eine noch sichtbare Erinnerung antippt
- **THEN** erscheint der normale Zugang und es werden keine Daten gezeigt
