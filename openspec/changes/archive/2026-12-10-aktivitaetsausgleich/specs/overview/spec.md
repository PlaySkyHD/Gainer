## ADDED Requirements

### Requirement: Aktivitätsausgleich auf der Ernährungskarte

Ist der Aktivitätsausgleich eines Tages nicht 0, SHALL die Ernährungskarte der Übersicht das Ziel einschließlich Ausgleich zeigen und darunter klein „inkl. +390 Aktivität“ bzw. „inkl. −135 Aktivität“. Bei 0 oder ausgeschaltetem Ausgleich MUST kein Zusatz stehen.

#### Scenario: Ziel mit Aktivitätsausgleich
- **GIVEN** Ruhetag-Ziel 2.730 kcal und ein Ausgleich von −135 kcal für heute
- **WHEN** die Übersicht erscheint
- **THEN** zeigt die Karte 2.595 kcal als Ziel und darunter „inkl. −135 Aktivität“

#### Scenario: Ohne Ausgleich kein Zusatz
- **GIVEN** der Ausgleich ist aus oder 0 kcal
- **WHEN** die Übersicht erscheint
- **THEN** zeigt die Karte das Ziel der Tagesart ohne Zusatz
