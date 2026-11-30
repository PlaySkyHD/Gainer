## ADDED Requirements

### Requirement: Planzeilen wischen und Aktionen

Planzeilen SHALL sich nach links wischen lassen, um den Plan nach Rückfrage zu archivieren; VoiceOver erreicht das über die Aktion „Archivieren“ und das Kontext-Sheet über „Aktionen“. Langes Drücken SHALL leichte Haptik geben. Im Bearbeiten-Modus MUST das Umordnen für VoiceOver über „Nach oben“ und „Nach unten“ gehen. Nach einem Ladefehler SHALL „Erneut laden“ angeboten werden.

#### Scenario: Plan wegwischen
- **GIVEN** der Plan „Push“ in der Planliste
- **WHEN** der Nutzer die Zeile nach links wischt und „Archivieren“ bestätigt
- **THEN** verschwindet die Zeile sofort, und VoiceOver sagt „„Push“ archiviert“ an

### Requirement: Speichern im Planeditor bestätigen

Im Planeditor SHALL „Speichern“ während des Speicherns einen Ladezustand zeigen, Erfolg kurz mit „Plan gespeichert“ bestätigen und Fehler oben nahe am Button anzeigen und ansagen. Planeinträge SHALL eine Druckrückmeldung zeigen, für VoiceOver Name und Sätze lesen und ihr Übungsmenü als Aktion anbieten.

#### Scenario: Plan speichern
- **GIVEN** ein geänderter Plan im Planeditor
- **WHEN** der Nutzer „Speichern“ tippt und das Speichern gelingt
- **THEN** erscheint kurz „Plan gespeichert“ mit Haptik und Ansage, ohne bleibenden Hinweis unter den Übungen

### Requirement: Training als Plan speichern bestätigen

Beim Speichern eines Trainings als Plan MUST „Überschreiben“ rot sein, und Erfolg SHALL kurz bestätigt werden statt mit einem Dialog.

#### Scenario: Gleichnamigen Plan überschreiben
- **GIVEN** ein Plan „Push“ existiert
- **WHEN** der Nutzer das Training „Push“ als Plan speichert
- **THEN** ist „Überschreiben“ im Dialog rot, und nach dem Speichern erscheint kurz „„Push“ als Plan gespeichert“

