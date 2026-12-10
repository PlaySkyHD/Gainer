## MODIFIED Requirements

### Requirement: Ablauf signalisieren

Beim Ablauf SHALL die App eine lokale Benachrichtigung „Pause vorbei“ zeigen, sofern Benachrichtigungen erlaubt sind: im Hintergrund und auf dem Sperrbildschirm mit dem gewählten Ton, bei geöffneter App ohne Ton der Benachrichtigung. Die geöffnete App MUST den gewählten Ton selbst abspielen, auch ohne Berechtigung, dazu eine Haptik. Die Anzeige MUST 0:00 zeigen, bis der nächste Satz vollständig erfasst ist oder der Nutzer die Pause beendet; negative Restzeiten DÜRFEN nicht erscheinen.

#### Scenario: Ablauf im Vordergrund
- **GIVEN** ein laufender Timer, Benachrichtigungen sind erlaubt, „Boxglocke“ ist gewählt und die App ist geöffnet
- **WHEN** die Restzeit 0 erreicht
- **THEN** erscheint die Benachrichtigung „Pause vorbei“ als Banner ohne eigenen Ton, die App spielt einmal die Boxglocke, das Gerät gibt eine Haptik, die Anzeige bleibt auf 0:00 und es startet kein neuer Timer

#### Scenario: Ablauf im Hintergrund
- **GIVEN** ein laufender Timer, Benachrichtigungen sind erlaubt und die App ist im Hintergrund oder das iPhone gesperrt
- **WHEN** die Restzeit 0 erreicht
- **THEN** erscheint die Benachrichtigung „Pause vorbei“ mit dem gewählten Ton, auch wenn die App nicht ausgeführt wird, und die App spielt keinen eigenen Ton

#### Scenario: Benachrichtigung entfällt nach Stop oder Schließen
- **GIVEN** ein laufender Timer mit geplanter Benachrichtigung
- **WHEN** der Nutzer „Anhalten“ (⏸) oder „Pause beenden“ tippt, das Training beendet oder löscht oder das Konto wechselt
- **THEN** wird die geplante Benachrichtigung entfernt und erscheint später nicht

#### Scenario: Rückkehr zur Trainingszeit
- **GIVEN** ein abgelaufener Timer mit Anzeige 0:00
- **WHEN** der Nutzer im nächsten Kraftsatz zunächst nur das Gewicht und dann die Wiederholungen einträgt
- **THEN** bleibt die Anzeige nach dem Gewicht auf 0:00 und verschwindet erst nach den Wiederholungen aus der Leiste

#### Scenario: Benachrichtigungen verweigert
- **GIVEN** der Nutzer hat Benachrichtigungen verweigert
- **WHEN** ein Timer bei geöffneter App abläuft
- **THEN** spielt die App den gewählten Ton und eine Haptik ab, das Training wird nicht blockiert und bei späterem Öffnen aus dem Hintergrund zeigt die App den abgelaufenen Zustand

### Requirement: Timerton wählen

Der Nutzer SHALL einen Ablaufton aus einer Liste wählen können; ein Tipp spielt den Ton zur Probe. Der gewählte Ton MUST für die Benachrichtigung „Pause vorbei“ und den Ton der geöffneten App bei Pausenende gelten.

#### Scenario: Ton wählen
- **GIVEN** die Liste „Timersound“
- **WHEN** der Nutzer „Gong“ antippt
- **THEN** ertönt der Gong, „Gong“ ist abgehakt und die nächste Benachrichtigung „Pause vorbei“ sowie der Ton der geöffneten App nutzen den Gong

## ADDED Requirements

### Requirement: Timerton im Stummmodus und neben Musik

Spielt die App einen Timerton selbst (Pausenende oder Probe), MUST er auch im Stummmodus hörbar sein. Laufende Wiedergabe anderer Apps MUST weiterlaufen und darf nur während des Tons leiser werden; danach SHALL die App die Audio-Wiedergabe wieder freigeben. Ausgenommen ist der iOS-Standardton „System“, der dem Stummschalter folgt. Scheitert der gewählte Ton bei Pausenende, MUST die App ersatzweise den iOS-Standardton abspielen.

#### Scenario: Stummmodus mit Musik
- **GIVEN** das iPhone ist stumm geschaltet, Musik läuft und „Fahrradklingel“ ist gewählt
- **WHEN** die Pause bei geöffneter App abläuft
- **THEN** ertönt die Fahrradklingel, die Musik läuft weiter, ist während des Tons leiser und danach wieder in voller Lautstärke

#### Scenario: Probe im Stummmodus
- **GIVEN** das iPhone ist stumm geschaltet und die Liste „Timersound“ ist offen
- **WHEN** der Nutzer „Gong“ antippt
- **THEN** ertönt der Gong

#### Scenario: Gewählter Ton scheitert
- **GIVEN** die App ist geöffnet und kann den gewählten Ton nicht abspielen, etwa weil ein Anruf die Audio-Wiedergabe belegt
- **WHEN** die Pause abläuft
- **THEN** ertönt der iOS-Standardton und das Gerät gibt eine Haptik
