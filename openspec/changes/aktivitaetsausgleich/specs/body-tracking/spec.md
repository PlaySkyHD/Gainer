## MODIFIED Requirements

### Requirement: Tagesaktivität auf dem Server

Der Server MUST je Nutzer und Datum einen Tag mit ganzen Schritten (0–200.000) und aktiver Energie (0–20.000 kcal) halten, Basisversionen prüfen und Nutzer isolieren. Aktive Energie MUST nur über den eingeschalteten Aktivitätsausgleich (`nutrition-targets`) in Tagesziele einfließen, nie in Rechner oder Vorschläge; die Schritte zählen für den Aktivitätsvorschlag wie die eines Check-ins, je Tag der höhere Wert.

#### Scenario: Tag ohne Check-in zählt für den Vorschlag
- **GIVEN** 20 Tage Tagesaktivität mit Schritten und keine Check-ins im Fenster
- **WHEN** der Aktivitätsvorschlag berechnet wird
- **THEN** zählen 20 Schritttage und es gibt eine vorgeschlagene Alltagsstufe

#### Scenario: Aktive Energie nur mit Ausgleich im Ziel
- **GIVEN** Nutzer A hat für gestern 1.150 kcal aktive Energie und den Aktivitätsausgleich aus, Nutzer B hat eigene Tage mit Ausgleich an
- **WHEN** der Server das Ziel von heute für Nutzer A bestimmt
- **THEN** ist es das Ziel der Tagesart ohne Ausgleich, und die Tage von B fließen nicht ein
