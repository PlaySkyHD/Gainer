## MODIFIED Requirements

### Requirement: Kompakte Timerleiste beim Eintragen

Während eines aktiven Trainings SHALL eine kompakte Leiste die Pause zeigen, sobald eine läuft, angehalten oder abgelaufen ist, auch über der Zahlentastatur; die Zahl trägt die Beschriftung „Pause“, die Trainingszeit steht im Kopf des Trainings. Ist der automatische Start aus und keine Pause aktiv, SHALL der Schnellstart unten die Pause mit einem Tipp starten. Öffnen und Schließen der großen Timeransicht MUST Eingabefokus und eingegebene Werte erhalten.

#### Scenario: Timer während der Eingabe
- **GIVEN** ein fokussiertes Gewichtsfeld mit sichtbarer Zahlentastatur und laufendem Timer
- **WHEN** der Nutzer einen Wert tippt
- **THEN** bleibt die Restzeit sichtbar und der Wert wird gespeichert

#### Scenario: Pause mit einem Tipp
- **GIVEN** ein aktives Training, „Timer automatisch starten“ ist aus, keine Pause läuft und die Vorgabe Normal ist 3:00
- **WHEN** der Nutzer nach einem normalen Satz „Normal · 3:00“ tippt
- **THEN** läuft die Pause mit 3:00 und die Leiste zeigt „Pause“ mit der Restzeit

### Requirement: Pause starten als Hauptaktion

Sobald seit Trainingsbeginn bzw. seit Beginn der letzten Pause ein Satz erfasst ist, SHALL die Schnellstart-Taste der vorgewählten Pausenart als Signaltaste die Hauptaktion des Trainingsscreens sein und auch bei offener Zahlentastatur über der Zahlenleiste stehen; sonst ist sie tonal. Eine zweite Pausentaste ist immer tonal. Der Zustand MUST nach Minimieren und Wiederöffnen erhalten bleiben. „Timer automatisch starten“ bleibt standardmäßig aus.

#### Scenario: Satz per Tastatur erfasst
- **GIVEN** „Timer automatisch starten“ ist aus, keine Pause läuft und die Vorgabe Normal ist 3:00
- **WHEN** der Nutzer einen normalen Satz per Tastatur vollständig einträgt
- **THEN** erscheinen über der Zahlenleiste „Aufwärmen · 2:00“ tonal und „Normal · 3:00“ als Signaltaste, und ein Tipp auf „Normal · 3:00“ startet die Pause mit 3:00

#### Scenario: Gefüllt nach Minimieren
- **GIVEN** „Normal · 3:00“ ist nach einem erfassten Satz die Signaltaste
- **WHEN** der Nutzer das Training minimiert und wieder öffnet
- **THEN** ist „Normal · 3:00“ weiter die Signaltaste

#### Scenario: Ruhig ohne neuen Satz
- **GIVEN** eine Pause wurde beendet und seitdem ist kein Satz erfasst
- **WHEN** der Nutzer den Trainingsscreen ansieht
- **THEN** stehen beide Pausentasten tonal ohne Signalfläche da

## ADDED Requirements

### Requirement: Zwei Pausentasten unten

Ist der Schalter „Zwei Pausentasten“ an (Standard), SHALL der Schnellstart unten „Aufwärmen · M:SS“ und „Normal · M:SS“ mit den aktuellen Vorgaben zeigen, ab Textgröße 1,3 untereinander, jede Taste mindestens 44 pt hoch. Die vorgewählte Art MUST ihre Bereit-Dauer starten, die andere ihre Vorgabe und wird danach vorgewählt. Ist der Schalter aus, SHALL unten „Pause starten · M:SS“ mit der Bereit-Dauer stehen. Der Schalter gilt lokal ohne Sync.

#### Scenario: Aufwärmpause unten starten
- **GIVEN** die Vorgaben 2:00 und 3:00, Normal ist vorgewählt und keine Pause läuft
- **WHEN** der Nutzer unten „Aufwärmen · 2:00“ tippt
- **THEN** läuft eine Pause mit 2:00, Aufwärmen ist vorgewählt, und das Training enthält keinen neuen Satz

#### Scenario: Schalter aus
- **GIVEN** der Nutzer schaltet in den Training-Optionen „Zwei Pausentasten“ aus
- **WHEN** keine Pause läuft
- **THEN** steht unten nur „Pause starten · 3:00“, nach einem Neustart weiterhin, und keine Änderung wartet im Sync

#### Scenario: Große Schrift unten
- **GIVEN** die Textgröße 1,3 oder 2
- **WHEN** der Nutzer das Training im Bereit-Zustand ansieht
- **THEN** stehen beide Pausentasten untereinander, jede mindestens 44 pt hoch, VoiceOver nennt Art und Dauer, und nichts läuft über
