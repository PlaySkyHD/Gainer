## MODIFIED Requirements

### Requirement: Karte Deine Woche

Die Übersicht SHALL nur für heute als erste Karte „Deine Woche“ mit Zeitraum der Vorwoche, Kennzahl-Kacheln im 2×2-Raster und Trainingsstreifen zeigen, von Montag bis Sonntag, wenn die Vorwoche Daten hat und diese Woche auf dem Gerät weder geöffnet noch per × geschlossen wurde. Tippen MUST das Sheet „Wochenrückschau“ öffnen. Der Merker MUST lokal je Gerät und Konto liegen und DARF NICHT synchronisiert werden.

#### Scenario: Montag
- **GIVEN** die Vorwoche hat Trainings mit Wochenziel, Ernährung mit Zielen und Gewicht mit Vorwoche
- **WHEN** der Nutzer am Montag die Übersicht für heute öffnet
- **THEN** steht oben die Karte „Deine Woche“ mit dem Zeitraum der Vorwoche, vier Kacheln und dem Trainingsstreifen

#### Scenario: Geschlossen
- **GIVEN** der Nutzer hat die Karte am Dienstag per × geschlossen
- **WHEN** er am Donnerstag die Übersicht öffnet
- **THEN** fehlt die Karte, und ab dem nächsten Montag erscheint die Karte der dann abgeschlossenen Woche

#### Scenario: Ohne Daten oder anderer Tag
- **GIVEN** die Vorwoche hat keine Daten oder der Nutzer sieht sich gestern an
- **WHEN** die Übersicht angezeigt wird
- **THEN** erscheint keine Karte „Deine Woche“

#### Scenario: Nur Cardio, Schritte oder Wasser
- **GIVEN** die Vorwoche hat nur Schritte
- **WHEN** der Nutzer am Montag die Übersicht öffnet
- **THEN** zeigt die Karte „Cardio, Schritte und Wasser ansehen“ statt Kacheln und keinen Trainingsstreifen
