## MODIFIED Requirements

### Requirement: Timer automatisch starten

Ist „Timer automatisch starten“ eingeschaltet, SHALL der Timer mit der Vorgabe der vorgewählten Pausenart starten, sobald im aktiven Training ein Satz erfasst wird, bei Tastatureingabe also mit deren Abschluss, und kein Timer läuft oder pausiert ist. Die Einstellung MUST standardmäßig aus sein.

#### Scenario: Satz erfasst mit Automatik
- **GIVEN** „Timer automatisch starten“ ist an, die Vorgabe Normal ist 2:00 und kein Timer läuft
- **WHEN** der Nutzer Gewicht und Wiederholungen eines Arbeitssatzes einträgt und das Feld verlässt
- **THEN** läuft der Timer mit 2:00

#### Scenario: Laufender Timer bleibt
- **GIVEN** „Timer automatisch starten“ ist an und ein Timer läuft mit 0:40 Restzeit
- **WHEN** der Nutzer einen weiteren Satz erfasst
- **THEN** läuft der Timer unverändert weiter

#### Scenario: Keine Pause während der Eingabe
- **GIVEN** „Timer automatisch starten“ ist an, kein Timer läuft und Satz 1 hat 80 kg
- **WHEN** der Nutzer „1“ ins Wdh.-Feld tippt und im Feld bleibt
- **THEN** läuft noch keine Pause und die Tastatur bleibt offen

### Requirement: Pause starten als Hauptaktion

Sobald seit Trainingsbeginn bzw. seit Beginn der letzten Pause ein Satz erfasst ist, SHALL die Schnellstart-Taste der vorgewählten Pausenart als Signaltaste die Hauptaktion des Trainingsscreens sein und auch bei offener Zahlentastatur über der Zahlenleiste stehen; sonst ist sie tonal. Eine zweite Pausentaste ist immer tonal. Der Zustand MUST nach Minimieren und Wiederöffnen erhalten bleiben. „Timer automatisch starten“ bleibt standardmäßig aus.

#### Scenario: Satz per Tastatur erfasst
- **GIVEN** „Timer automatisch starten“ ist aus, keine Pause läuft und die Vorgabe Normal ist 3:00
- **WHEN** der Nutzer einen normalen Satz per Tastatur vollständig einträgt und mit „weiter“ ins nächste Feld wechselt
- **THEN** erscheinen bei weiter offener Tastatur über der Zahlenleiste „Aufwärmen · 2:00“ tonal und „Normal · 3:00“ als Signaltaste, und ein Tipp auf „Normal · 3:00“ startet die Pause mit 3:00

#### Scenario: Gefüllt nach Minimieren
- **GIVEN** „Normal · 3:00“ ist nach einem erfassten Satz die Signaltaste
- **WHEN** der Nutzer das Training minimiert und wieder öffnet
- **THEN** ist „Normal · 3:00“ weiter die Signaltaste

#### Scenario: Ruhig ohne neuen Satz
- **GIVEN** eine Pause wurde beendet und seitdem ist kein Satz erfasst
- **WHEN** der Nutzer den Trainingsscreen ansieht
- **THEN** stehen beide Pausentasten tonal ohne Signalfläche da
