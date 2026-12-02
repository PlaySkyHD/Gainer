## MODIFIED Requirements

### Requirement: Heutiges Training im Trainings-Tab

Der Trainings-Tab (Pläne) und die Übersicht SHALL eine Karte für heute zeigen:
- Ist ein Training geplant und noch nicht erledigt: „Heute: <Plan>“ mit „Starten“.
- Ist das Training erledigt: „Heute erledigt: <Plan>“.
- Ist ein Ruhetag oder pausiert: „Ruhetag“ mit dem nächsten geplanten Training und dessen Tag.
- Gibt es keinen Rhythmus: „Rhythmus einrichten“.

„Starten“ MUST das Training aus dem Plan genauso starten wie aus der Planliste.

#### Scenario: Ruhetag
- **GIVEN** heute ist Ruhetag und Donnerstag ist Pull geplant
- **WHEN** der Nutzer den Trainings-Tab öffnet
- **THEN** zeigt die Karte „Ruhetag · Nächstes: Pull am Do“

## ADDED Requirements

### Requirement: Laufendes Training auf der Heute-Karte

Läuft ein Training, SHALL die Karte für heute in Trainings-Tab und Übersicht „Läuft: <Titel>“ mit der Trainingszeit und „Fortsetzen“ zeigen. „Fortsetzen“ MUST das laufende Training öffnen und kein zweites starten.

#### Scenario: Laufendes Training
- **GIVEN** das Training „Ganzkörper A“ läuft minimiert
- **WHEN** der Nutzer die Übersicht öffnet
- **THEN** zeigt die Karte „Läuft: Ganzkörper A“ mit Trainingszeit und „Fortsetzen“ statt „Starten“

### Requirement: Heute-Karte im Tagebuch

Ist heute ein Training geplant und offen und läuft keines, SHALL die Karte für heute mit „Starten“ auch oben im Tagebuch des Trainings-Tabs stehen.

#### Scenario: Heute-Karte im Tagebuch
- **GIVEN** heute ist Ganzkörper A geplant und noch offen, kein Training läuft
- **WHEN** der Nutzer im Trainings-Tab das Tagebuch öffnet
- **THEN** steht oben die Karte „Heute: Ganzkörper A“ mit „Starten“

### Requirement: Tagesaktionen der Heute-Karte

Gibt es für heute Tagesaktionen, SHALL die Karte in Trainings-Tab und Übersicht oben rechts einen runden Knopf „…“ (VoiceOver „Tagesaktionen“) zeigen. Er MUST direkt am Knopf ein Pull-down-Menü mit den zulässigen Aktionen öffnen, Hinweise als Untertitel, und die gewählte Aktion ohne weiteres Sheet ausführen; „Verschieben…“ führt zur Tagauswahl. Langes Drücken und die VoiceOver-Aktion „Tagesaktionen“ öffnen das Kontext-Sheet.

#### Scenario: Tagesaktionen über den Knopf
- **GIVEN** heute ist Push geplant und noch offen
- **WHEN** der Nutzer auf der Heute-Karte „…“ tippt und „Überspringen“ wählt
- **THEN** öffnet sich kein Sheet mit Titel, und die Karte zeigt „Push: Übersprungen“

#### Scenario: Mehrere Trainings heute
- **GIVEN** heute sind Push und das von gestern verschobene Pull geplant
- **WHEN** der Nutzer auf der Heute-Karte „…“ tippt
- **THEN** nennt das Menü die Einträge mit ihrem Training, etwa „Push: Überspringen“ und „Pull: Überspringen“

#### Scenario: Langes Drücken
- **GIVEN** heute ist Push geplant und noch offen
- **WHEN** der Nutzer die Heute-Karte lange drückt
- **THEN** öffnet sich das Kontext-Sheet mit den Tagesaktionen
