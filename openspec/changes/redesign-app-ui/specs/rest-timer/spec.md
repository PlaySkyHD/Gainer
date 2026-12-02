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

Die kompakte Timerleiste SHALL als dunkles Anzeigefenster unten schweben: oben eine Segmentskala, links eine neutrale Taste zum Anhalten und Fortsetzen (laufend ⏸, VoiceOver „Anhalten“; angehalten ▶, „Fortsetzen“), mittig der Countdown unter der Kennung „Pause · von M:SS“ bzw. „Angehalten“, bei laufender oder angehaltener Pause „+15 s“, rechts ✕ („Pause beenden“). Ein Stopp-Symbol MUST entfallen. Hochziehen oder Antippen der Leiste sowie der Timer-Knopf im Kopf öffnen die große Ansicht.

#### Scenario: Große Ansicht öffnen
- **GIVEN** keine Pause läuft und der Timer steht auf 3:00
- **WHEN** der Nutzer im Kopf des Trainings „Timer“ tippt
- **THEN** erscheint die große Ansicht mit voller Segmentskala, 3:00, der Signaltaste ▶ „Start“ sowie der Schnellwahl 1:00, 2:00, 3:00 und „+“

#### Scenario: Laufender Timer
- **GIVEN** die große Ansicht mit laufendem Timer
- **WHEN** Zeit vergeht
- **THEN** läuft die Segmentskala proportional ab und die mittlere Taste ist neutral mit dem Pause-Symbol ⏸

#### Scenario: Große Ansicht nach unten wischen
- **GIVEN** die große Ansicht mit laufendem Timer
- **WHEN** der Nutzer sie nach unten wischt
- **THEN** schließt sie sich zur kompakten Leiste und der Timer läuft weiter

#### Scenario: Pause anhalten
- **GIVEN** die große Ansicht mit laufendem Timer
- **WHEN** der Nutzer die mittlere Taste ⏸ tippt
- **THEN** steht der Timer, die Taste zeigt ▶, und die Leiste zeigt ▶ und die Kennung „Angehalten“

### Requirement: Stop pausiert, Start setzt fort

Anhalten (⏸) MUST einen laufenden Timer mit erhaltener Restzeit anhalten; Fortsetzen (▶) setzt ihn mit dieser Restzeit fort. Die Trainingszeit läuft dabei unverändert weiter.

#### Scenario: Pausieren und fortsetzen
- **GIVEN** ein laufender Timer mit 1:10 Restzeit
- **WHEN** der Nutzer „Anhalten“ tippt, 30 Sekunden wartet und dann „Fortsetzen“ tippt
- **THEN** läuft der Timer mit 1:10 weiter und die Trainingszeit ist um die 30 Sekunden gewachsen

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

### Requirement: Schließen setzt zurück

„Pause beenden“ (X in der Leiste oder tonale Taste „Pause beenden“ in der großen Ansicht) MUST den Timer beenden; im Bereit- oder Ablaufzustand beendet auch das X der großen Ansicht. Bei laufender oder angehaltener Pause schließt die große Ansicht nur über Minimieren oder Wischen, und die Pause läuft weiter. Beim erneuten Öffnen SHALL die zuletzt gestartete Ausgangsdauer im Bereit-Zustand bereitstehen, nicht die alte Restzeit.

#### Scenario: Nach X erneut öffnen
- **GIVEN** ein auf 3:00 gestarteter Timer mit 1:00 Restzeit
- **WHEN** der Nutzer „Pause beenden“ tippt und die Timeransicht später erneut öffnet
- **THEN** stehen 3:00 im Bereit-Zustand bereit und eine eventuell geplante Ablaufbenachrichtigung ist entfernt

#### Scenario: Große Ansicht minimieren
- **GIVEN** eine laufende Pause mit 1:20 Restzeit und offener großer Ansicht
- **WHEN** der Nutzer den Pfeil nach unten tippt
- **THEN** schließt die große Ansicht, die Leiste zeigt weiter die Restzeit und die Ablaufbenachrichtigung bleibt geplant

### Requirement: Ablauf signalisieren

Beim Ablauf SHALL die App eine lokale Benachrichtigung „Pause vorbei“ mit Ton zeigen – im Hintergrund, auf dem Sperrbildschirm und auch bei geöffneter App –, sofern Benachrichtigungen erlaubt sind; bei geöffneter App zusätzlich eine Haptik. Ohne Berechtigung MUST die geöffnete App ersatzweise einen kurzen Ton abspielen. Die Anzeige MUST 0:00 zeigen, bis der nächste Satz vollständig erfasst ist oder der Nutzer die Pause beendet; negative Restzeiten DÜRFEN nicht erscheinen.

#### Scenario: Ablauf im Vordergrund
- **GIVEN** ein laufender Timer, Benachrichtigungen sind erlaubt und die App ist geöffnet
- **WHEN** die Restzeit 0 erreicht
- **THEN** erscheint die Benachrichtigung „Pause vorbei“ als Banner mit Ton, das Gerät gibt eine Haptik, es ertönt kein zweiter Ton aus der App, die Anzeige bleibt auf 0:00 und es startet kein neuer Timer

#### Scenario: Ablauf im Hintergrund
- **GIVEN** ein laufender Timer, Benachrichtigungen sind erlaubt und die App ist im Hintergrund oder das iPhone gesperrt
- **WHEN** die Restzeit 0 erreicht
- **THEN** erscheint die Benachrichtigung „Pause vorbei“ mit Ton, auch wenn die App nicht ausgeführt wird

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
- **THEN** spielt die App einen kurzen Ton und eine Haptik ab, das Training wird nicht blockiert und bei späterem Öffnen aus dem Hintergrund zeigt die App den abgelaufenen Zustand

### Requirement: Anpassen nur, solange es wirkt

In der großen Ansicht MUST „−15 s“ und „+15 s“ nach Ablauf deaktiviert sein und „+15 s“ in der Leiste fehlen, weil sie dann nichts ändern, und für VoiceOver „15 Sekunden weniger“ bzw. „15 Sekunden mehr“ heißen.

#### Scenario: Abgelaufene Pause verlängern
- **GIVEN** die Pause ist abgelaufen und die große Ansicht offen
- **WHEN** der Nutzer „+15 s“ betrachtet
- **THEN** ist der Button ausgegraut und für VoiceOver deaktiviert

### Requirement: Live-Activity-Layout

Die Sperrbildschirm-Karte SHALL in Hell und Dunkel ein dunkles Anzeigefenster sein und ohne Abschneiden in die von iOS erlaubte Höhe passen: oben App-Icon und Trainingstitel, während einer Pause rechtsbündig die Trainingszeit; darunter links die Pause mit Fortschrittsbalken in Signalfarbe (ohne Pause die Übung), rechts Satzposition mit Satzquadraten, Zielwert und „Übung x/y“. Die kompakte Dynamic Island zeigt links den kleinen Pausenring oder das Icon und rechts Countdown oder Trainingszeit.

#### Scenario: Pause mit Übung
- **GIVEN** Details aktiv, Training „Legs 2“, Beinbeuger mit zwei Sätzen, der erste erfasst, Pause läuft mit 0:32
- **WHEN** das iPhone gesperrt ist
- **THEN** zeigt die Karte links den Countdown 0:32 groß in Fenstertextfarbe mit Fortschrittsbalken in Signalfarbe und rechts „Beinbeuger - Sitzen“, „Satz 2 von 2“ mit Satzquadraten (erledigt in Signalfarbe, aktuell gerahmt, offen in der Steuerfarbe des Fensters) und den Zielwert, sofern vorhanden

#### Scenario: Sperrbildschirm mit Details
- **GIVEN** Detailfreigabe aktiv, Training „Legs 2“, Übung „Beinbeuger - Sitzen“, erster von zwei Sätzen, kein Timer
- **WHEN** das iPhone gesperrt ist
- **THEN** zeigt die Karte „Legs 2“, die Trainingszeit, „Beinbeuger - Sitzen“ und „Satz 1 von 2“

#### Scenario: Details abgeschaltet
- **GIVEN** Details sind abgeschaltet und eine Pause läuft
- **WHEN** das iPhone gesperrt ist
- **THEN** zeigt die Karte „Pause“, den Countdown und die Trainingszeit, ohne Übung, Satzposition und Zielwert

### Requirement: Shortcuts bedienbar

Shortcut-Tasten und das Lösch-Minus der Shortcuts SHALL mindestens 44 pt groß sein. Das Umordnen der Shortcuts MUST für VoiceOver über die Aktionen „Nach oben“ und „Nach unten“ gehen.

#### Scenario: Shortcut mit VoiceOver verschieben
- **GIVEN** die Shortcuts 1:00 und 2:00
- **WHEN** VoiceOver bei 2:00 „Nach oben“ ausführt
- **THEN** steht 2:00 vor 1:00

### Requirement: Ablauf in der Timerleiste

Ist die Pause abgelaufen, SHALL sich die Timerleiste einmal umkehren und danach die Kennung „Pause vorbei“ über „0:00“ zeigen, und VoiceOver SHALL es ansagen; der Zustand darf nicht nur über die Farbe erkennbar sein. Der Countdown der Leiste SHALL für VoiceOver ein Button „Pausentimer M:SS, Timer öffnen“ sein.

#### Scenario: Pause läuft ab
- **GIVEN** eine laufende Pause mit 0:01
- **WHEN** sie abläuft
- **THEN** zeigt die Leiste „Pause vorbei“ über „0:00“ und VoiceOver sagt „Pause vorbei“ an

## ADDED Requirements

### Requirement: Pause starten als Hauptaktion

Sobald seit Trainingsbeginn bzw. seit Beginn der letzten Pause ein Satz erfasst ist, SHALL „Pause starten · M:SS“ als Signaltaste die Hauptaktion des Trainingsscreens sein und auch bei offener Zahlentastatur über der Zahlenleiste stehen; sonst ist sie eine tonale Taste. Der Zustand MUST nach Minimieren und Wiederöffnen erhalten bleiben. „Timer automatisch starten“ bleibt standardmäßig aus.

#### Scenario: Satz per Tastatur erfasst
- **GIVEN** „Timer automatisch starten“ ist aus und keine Pause läuft
- **WHEN** der Nutzer einen Satz per Tastatur vollständig einträgt
- **THEN** erscheint über der Zahlenleiste die Signaltaste „Pause starten · 3:00“, und ein Tipp darauf startet die Pause mit 3:00

#### Scenario: Gefüllt nach Minimieren
- **GIVEN** „Pause starten · 3:00“ ist nach einem erfassten Satz die Signaltaste
- **WHEN** der Nutzer das Training minimiert und wieder öffnet
- **THEN** ist „Pause starten · 3:00“ weiter die Signaltaste

#### Scenario: Ruhig ohne neuen Satz
- **GIVEN** eine Pause wurde beendet und seitdem ist kein Satz erfasst
- **WHEN** der Nutzer den Trainingsscreen ansieht
- **THEN** steht „Pause starten“ als tonale Taste ohne Signalfläche da

### Requirement: Aufbau der großen Timeransicht

Die große Timeransicht SHALL in Hell und Dunkel ein dunkles Anzeigefenster mit Griff sein und den großen Countdown, darunter eine Segmentskala mit Zeiger (eine Zelle je 30 s), die Tasten „−15 s“, Anhalten bzw. Fortsetzen (⏸/▶) und „+15 s“ sowie, solange keine Pause läuft, die Schnellwahl als gleich breite Tasten mit „+“ zeigen. Bei laufender oder angehaltener Pause minimiert ein Pfeil nach unten die große Ansicht, ohne die Pause zu beenden; die tonale Taste „Pause beenden“ beendet sie ausdrücklich.

#### Scenario: Angehaltene Pause minimieren
- **GIVEN** eine angehaltene Pause mit 1:20 Restzeit und offener großer Ansicht
- **WHEN** der Nutzer den Pfeil nach unten tippt
- **THEN** schließt die große Ansicht, und die Leiste zeigt ▶, „Angehalten“ und 1:20

#### Scenario: Pause in der großen Ansicht beenden
- **GIVEN** eine laufende Pause und die große Ansicht ist offen
- **WHEN** der Nutzer „Pause beenden“ tippt
- **THEN** ist die Pause beendet, und die Leiste zeigt keinen Countdown mehr

#### Scenario: Dunkles Fenster im Hellmodus
- **GIVEN** das iPhone steht im Hellmodus und eine Pause läuft
- **WHEN** der Nutzer die große Ansicht öffnet
- **THEN** ist sie dunkel wie die Pausenleiste, und Countdown und Tasten stehen in heller Schrift
