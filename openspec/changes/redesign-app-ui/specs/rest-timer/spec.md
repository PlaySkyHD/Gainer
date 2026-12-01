## MODIFIED Requirements

### Requirement: Kompakte Timerleiste beim Eintragen

Während eines aktiven Trainings SHALL eine kompakte Leiste die Pause zeigen, sobald eine läuft, angehalten oder abgelaufen ist, auch über der Zahlentastatur; die Zahl trägt die Beschriftung „Pause“, die Trainingszeit steht im Kopf des Trainings. Ist der automatische Start aus und keine Pause aktiv, SHALL unten „Pause starten · M:SS“ die Pause mit einem Tipp starten. Öffnen und Schließen der großen Timeransicht MUST Eingabefokus und eingegebene Werte erhalten.

#### Scenario: Timer während der Eingabe
- **GIVEN** ein fokussiertes Gewichtsfeld mit sichtbarer Zahlentastatur und laufendem Timer
- **WHEN** der Nutzer einen Wert tippt
- **THEN** bleibt die Restzeit sichtbar und der Wert wird gespeichert

#### Scenario: Pause mit einem Tipp
- **GIVEN** ein aktives Training, „Timer automatisch starten“ ist aus und keine Pause läuft
- **WHEN** der Nutzer nach einem Satz „Pause starten · 3:00“ tippt
- **THEN** läuft die Pause mit 3:00 und die Leiste zeigt „Pause“ mit der Restzeit

### Requirement: Kompakte und große Timeransicht

Die kompakte Timerleiste SHALL am unteren Rand mit Griff, Start/Stopp-Button links, Countdown mit Beschriftung „Pause“ mittig und Schließen rechts liegen; der Stopp-Zustand ist orange. Hochziehen oder Antippen der Leiste sowie der Timer-Knopf im Kopf des Trainings öffnen die große Ansicht mit Griff, Ring-Fortschritt, großem Countdown, „−15s“, rundem Start/Stopp-Button, „+15s“ und einer Reihe runder Shortcut-Buttons mit „+“ zum Anlegen.

#### Scenario: Große Ansicht öffnen
- **GIVEN** keine Pause läuft und der Timer steht auf 03:00
- **WHEN** der Nutzer im Kopf des Trainings „Timer“ tippt
- **THEN** erscheint die große Ansicht mit vollem Ring, 03:00, türkisem Start-Button sowie Shortcuts 01:00, 02:00, 03:00 und „+“

#### Scenario: Laufender Timer
- **GIVEN** die große Ansicht mit laufendem Timer
- **WHEN** Zeit vergeht
- **THEN** nimmt der Ring proportional ab und der zentrale Button ist orange mit Stopp-Symbol

#### Scenario: Große Ansicht nach unten wischen
- **GIVEN** die große Ansicht mit laufendem Timer
- **WHEN** der Nutzer sie nach unten wischt
- **THEN** schließt sie sich zur kompakten Leiste und der Timer läuft weiter

### Requirement: Shortcuts verwalten

„Timer bearbeiten“ SHALL die Shortcuts als Liste zeigen, in der der Nutzer Einträge löschen, per Ziehgriff sortieren und neue Einträge zwischen 5 Sekunden und 30 Minuten hinzufügen kann. Die Dauer für einen neuen Shortcut SHALL im selben Sheet mit Minus, Plus und Vorschlägen gewählt werden, nicht in einem zweiten Sheet.

#### Scenario: Shortcut löschen und sortieren
- **GIVEN** die Shortcuts 1:00, 2:00 und 3:00
- **WHEN** der Nutzer 3:00 löscht und 2:00 vor 1:00 zieht
- **THEN** zeigt die Timeransicht die Shortcuts 2:00 und 1:00 in dieser Reihenfolge

#### Scenario: Neuer Shortcut im selben Sheet
- **GIVEN** der Pausentimer ist offen
- **WHEN** der Nutzer „+“ tippt, 1:30 wählt und „Hinzufügen“ tippt
- **THEN** erscheint 1:30 bei den Shortcuts, ohne dass ein zweites Sheet geöffnet war
