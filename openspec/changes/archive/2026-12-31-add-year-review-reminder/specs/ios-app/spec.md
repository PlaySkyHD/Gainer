# Delta ios-app

## MODIFIED Requirements

### Requirement: Mitteilung öffnet den passenden Bereich

Tippt der Nutzer auf eine Erinnerung, SHALL die App nach Prüfung der Sitzung Training, das Check-in-Formular von heute, die Übersicht von heute oder darüber den Jahresrückblick öffnen und dabei nichts speichern. Ein laufendes Training MUST aktiv bleiben.

#### Scenario: Wochenrückschau antippen
- **GIVEN** ein angemeldetes Konto und eine zugestellte Erinnerung an die Wochenrückschau
- **WHEN** der Nutzer sie bei beendeter oder geöffneter App antippt
- **THEN** schließen sich offene Vollbilder und die Übersicht zeigt heute

#### Scenario: Jahresrückblick antippen
- **GIVEN** ein angemeldetes Konto, ein laufendes Training und die zugestellte Mitteilung „Dein 2026 ist fertig“
- **WHEN** der Nutzer sie bei beendeter oder geöffneter App antippt
- **THEN** öffnet sich der Rückblick über der Übersicht von heute, und das Training läuft weiter

#### Scenario: Ohne Sitzung
- **GIVEN** kein Konto ist angemeldet
- **WHEN** der Nutzer eine noch sichtbare Erinnerung antippt
- **THEN** erscheint der normale Zugang und es werden keine Daten gezeigt
