## ADDED Requirements

### Requirement: Pause in der Übersicht

Ein Pausentag SHALL in der Plan-Karte „Pause“ mit ihrem letzten Tag zeigen, darunter nur Trainings, die nicht entfallen, in jedem Modus. Im Monatskalender MUST er keine Markierung „Geplant“ oder „Verpasst“ tragen. Ist heute Pause, MUST die Karte „Heute wichtig“ fehlen.

#### Scenario: Künftiger Pausentag
- **GIVEN** am Freitag ist Beine geplant, und eine Pause geht von Donnerstag bis Sonntag
- **WHEN** der Nutzer Freitag antippt
- **THEN** zeigt die Plan-Karte „Pause“ mit „Bis So.“ und nicht „Beine“, und der Freitag trägt keine Markierung

#### Scenario: Kein Hinweis in der Pause
- **GIVEN** Push vom Montag ist verpasst, und heute beginnt eine Pause
- **WHEN** der Nutzer die Übersicht für heute öffnet
- **THEN** fehlt die Karte „Heute wichtig“

## MODIFIED Requirements

### Requirement: Plan-Karte

Die Plan-Karte SHALL das geplante Training mit Status zeigen (geplant, erledigt, verpasst, verschoben, übersprungen, Rhythmus verschoben, Ruhetag, „Stattdessen: …“) und die zulässigen Tagesaktionen aus `training-schedule` anbieten. Für heute zeigt sie das Panel „HEUTE · TRAINING“ aus `training-schedule`. „Training starten“ MUST nur am heutigen Tag erscheinen. Ohne Rhythmus MUST die Karte von heute auf „Rhythmus einrichten“ verweisen.

#### Scenario: Künftiger Tag
- **GIVEN** am Freitag ist Beine geplant
- **WHEN** der Nutzer Freitag antippt
- **THEN** zeigt nur die Plan-Karte „Beine“ mit „Verschieben…“ und „Überspringen“, aber ohne „Training starten“
