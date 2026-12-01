## MODIFIED Requirements

### Requirement: Heutiges Training im Trainings-Tab

Der Trainings-Tab und die Übersicht SHALL eine Karte für heute zeigen:
- Läuft ein Training: „Läuft: <Titel>“ mit der Trainingszeit und „Fortsetzen“.
- Ist ein Training geplant und noch nicht erledigt: „Heute: <Plan>“ mit „Starten“.
- Ist das Training erledigt: „Heute erledigt: <Plan>“.
- Ist ein Ruhetag oder pausiert: „Ruhetag“ mit dem nächsten geplanten Training und dessen Tag.
- Gibt es keinen Rhythmus: „Rhythmus einrichten“.

„Starten“ MUST das Training aus dem Plan genauso starten wie aus der Planliste. „Fortsetzen“ MUST das laufende Training öffnen und kein zweites starten.

#### Scenario: Ruhetag
- **GIVEN** heute ist Ruhetag und Donnerstag ist Pull geplant
- **WHEN** der Nutzer den Trainings-Tab öffnet
- **THEN** zeigt die Karte „Ruhetag · Nächstes: Pull am Do“

#### Scenario: Laufendes Training
- **GIVEN** das Training „Ganzkörper A“ läuft minimiert
- **WHEN** der Nutzer die Übersicht öffnet
- **THEN** zeigt die Karte „Läuft: Ganzkörper A“ mit Trainingszeit und „Fortsetzen“ statt „Starten“
