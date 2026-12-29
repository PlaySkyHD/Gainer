## MODIFIED Requirements

### Requirement: Karte Deine Woche

Die Übersicht SHALL nur für heute oben „Deine Woche“ mit Zeitraum der Vorwoche, Kennzahl-Kacheln im 2×2-Raster und Trainingsstreifen zeigen, von Montag bis Sonntag, wenn die Vorwoche Daten hat und diese Woche auf dem Gerät weder geöffnet noch per × geschlossen wurde. Tippen MUST das Sheet „Wochenrückschau“ öffnen. Der Merker MUST lokal je Gerät und Konto liegen und DARF NICHT synchronisiert werden.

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

## ADDED Requirements

### Requirement: Karte Dein Jahr

Vom 1. bis 31. Januar SHALL die Übersicht für heute über „Deine Woche“ die Karte „Dein <Vorjahr> ist fertig.“ zeigen, wenn das Vorjahr mindestens 5 Trainingstage hat und die Karte auf dem Gerät nicht per × ausgeblendet wurde. Tippen MUST den Jahresrückblick öffnen und lässt die Karte stehen. Der Merker MUST lokal je Gerät und Konto liegen und DARF NICHT synchronisiert werden. Ihre Fläche nutzt die Farben des Rückblicks und zählt nicht als Signal.

#### Scenario: Zeitraum
- **GIVEN** 2026 hat 58 Trainingstage
- **WHEN** der Nutzer die Übersicht am 1. oder 31. Januar 2027 öffnet
- **THEN** steht dort „Dein 2026 ist fertig.“ über „Deine Woche“, am 31. Dezember 2026 und 1. Februar 2027 nicht

#### Scenario: Ausgeblendet
- **GIVEN** der Nutzer hat die Karte per × ausgeblendet
- **WHEN** er die App am nächsten Tag neu startet
- **THEN** fehlt die Karte, und im Januar des Folgejahres erscheint die nächste
