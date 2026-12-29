## ADDED Requirements

### Requirement: Jahresrückblick in der Statistik

Das Segment Statistik SHALL unter „Wochenrückschau“ die Zeile „Dein <Vorjahr>“ zeigen, wenn das letzte abgeschlossene Jahr mindestens 5 Trainingstage hat; Tippen MUST den Jahresrückblick öffnen. Darunter MUST die Zeile fehlen. Das Ausblenden der Karte in der Übersicht ändert die Zeile nicht.

#### Scenario: Zeile im Sommer
- **GIVEN** 2026 hat 5 Trainingstage, und die Karte der Übersicht ist ausgeblendet
- **WHEN** der Nutzer im Juli 2027 die Statistik öffnet
- **THEN** steht unter „Wochenrückschau“ die Zeile „Dein 2026“ und öffnet den Rückblick

#### Scenario: Zu wenige Trainingstage
- **GIVEN** 2026 hat 4 Trainingstage
- **WHEN** der Nutzer 2027 die Statistik öffnet
- **THEN** fehlt die Zeile
