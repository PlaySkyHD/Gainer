## MODIFIED Requirements

### Requirement: Heutiges Training im Trainings-Tab

Der Trainings-Tab (Pläne) und die Übersicht SHALL eine Karte für heute zeigen; ist heute ein Training geplant und offen und läuft keines, steht die Karte mit „Starten“ auch oben im Tagebuch:
- Läuft ein Training: „Läuft: <Titel>“ mit der Trainingszeit und „Fortsetzen“.
- Ist ein Training geplant und noch nicht erledigt: „Heute: <Plan>“ mit „Starten“.
- Ist das Training erledigt: „Heute erledigt: <Plan>“.
- Ist ein Ruhetag oder pausiert: „Ruhetag“ mit dem nächsten geplanten Training und dessen Tag.
- Gibt es keinen Rhythmus: „Rhythmus einrichten“.

Gibt es für heute Tagesaktionen, SHALL die Karte oben rechts einen Knopf „…“ (VoiceOver „Tagesaktionen“) zeigen; langes Drücken öffnet sie ebenfalls. „Starten“ MUST das Training aus dem Plan genauso starten wie aus der Planliste. „Fortsetzen“ MUST das laufende Training öffnen und kein zweites starten.

#### Scenario: Ruhetag
- **GIVEN** heute ist Ruhetag und Donnerstag ist Pull geplant
- **WHEN** der Nutzer den Trainings-Tab öffnet
- **THEN** zeigt die Karte „Ruhetag · Nächstes: Pull am Do“

#### Scenario: Laufendes Training
- **GIVEN** das Training „Ganzkörper A“ läuft minimiert
- **WHEN** der Nutzer die Übersicht öffnet
- **THEN** zeigt die Karte „Läuft: Ganzkörper A“ mit Trainingszeit und „Fortsetzen“ statt „Starten“

#### Scenario: Heute-Karte im Tagebuch
- **GIVEN** heute ist Ganzkörper A geplant und noch offen, kein Training läuft
- **WHEN** der Nutzer im Trainings-Tab das Tagebuch öffnet
- **THEN** steht oben die Karte „Heute: Ganzkörper A“ mit „Starten“

#### Scenario: Tagesaktionen über den Knopf
- **GIVEN** heute ist Push geplant und noch offen
- **WHEN** der Nutzer auf der Heute-Karte „…“ tippt
- **THEN** öffnen sich die Tagesaktionen mit „Verschieben…“ und „Überspringen“
