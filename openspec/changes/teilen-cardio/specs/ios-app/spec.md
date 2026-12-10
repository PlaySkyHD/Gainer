## ADDED Requirements

### Requirement: Datenschutzseite nennt geteilte Cardio-Einheiten

Der Abschnitt „Geteilte Seiten“ der Seite `/datenschutz` MUST nennen, dass eine geteilte Cardio-Einheit Kopfwerte, Splits, Höhenprofil, Bestzeiten und Energie zeigt, mit Strecke deren Verlauf als Linie ohne Karte und ohne die Bereiche bis 200 m um Start und Ziel, Puls nur mit dem Schalter „Puls“, und dass dafür kein Kartendienst und kein neuer Empfänger Daten erhält.

#### Scenario: Cardio genannt
- **WHEN** ein Browser `GET /datenschutz` aufruft
- **THEN** nennt der Abschnitt „Geteilte Seiten“ die geteilte Cardio-Einheit, die auf 200 m verdeckten Bereiche um Start und Ziel, Puls nur mit Schalter und dass kein Kartendienst beteiligt ist
