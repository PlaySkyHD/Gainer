# rest-timer Specification

## Purpose
Manuell oder automatisch gestarteter Pausentimer eines aktiven Trainings mit Shortcuts, Ton und Benachrichtigung sowie die gemeinsame Darstellung von Trainingszeit und Pause in App, Live Activity und Dynamic Island.

## Requirements

### Requirement: Pausentimer startet nur bewusst

Ein Pausentimer MUST ausschließlich durch eine bewusste Nutzeraktion starten. Das Erfassen eines Satzes, das Öffnen der Timeransicht oder das Ablaufen eines vorherigen Timers DÜRFEN keinen Timer starten, es sei denn, der Nutzer hat „Timer automatisch starten“ eingeschaltet.

#### Scenario: Satz erfasst ohne Timeraktion
- **GIVEN** ein aktives Training ohne laufenden Timer und „Timer automatisch starten“ ist aus
- **WHEN** der Nutzer einen Satz vollständig einträgt
- **THEN** startet kein Pausentimer

#### Scenario: Timeransicht öffnen
- **GIVEN** der Timer ist auf 3:00 eingestellt
- **WHEN** der Nutzer die Timeransicht öffnet
- **THEN** zeigt sie 3:00 im Bereit-Zustand und läuft erst nach Tippen auf Start

### Requirement: Dauer wählen und Shortcuts

Der Nutzer SHALL die Dauer zwischen 5 Sekunden und 30 Minuten frei einstellen, vor und während des Laufs um ±15 Sekunden ändern sowie eigene Dauer-Shortcuts anlegen, auswählen und löschen können. Shortcuts werden pro Konto auf dem Gerät gespeichert; Standard sind 1:00, 2:00 und 3:00.

#### Scenario: Shortcut verwenden
- **GIVEN** ein eigener Shortcut 2:30
- **WHEN** der Nutzer ihn antippt
- **THEN** läuft sofort ein Timer mit 2:30

#### Scenario: Laufzeit verlängern
- **GIVEN** ein laufender Timer mit 0:40 Restzeit
- **WHEN** der Nutzer +15 s tippt
- **THEN** beträgt die Restzeit 0:55 und Live Activity sowie Benachrichtigung werden auf das neue Ende aktualisiert

### Requirement: Stop pausiert, Start setzt fort

Anhalten (⏸) MUST einen laufenden Timer mit erhaltener Restzeit anhalten; Fortsetzen (▶) setzt ihn mit dieser Restzeit fort. Die Trainingszeit läuft dabei unverändert weiter.

#### Scenario: Pausieren und fortsetzen
- **GIVEN** ein laufender Timer mit 1:10 Restzeit
- **WHEN** der Nutzer „Anhalten“ tippt, 30 Sekunden wartet und dann „Fortsetzen“ tippt
- **THEN** läuft der Timer mit 1:10 weiter und die Trainingszeit ist um die 30 Sekunden gewachsen

### Requirement: Schließen setzt zurück

„Pause beenden“ (X in der Leiste oder tonale Taste „Pause beenden“ in der großen Ansicht) MUST den Timer beenden; im Bereit- oder Ablaufzustand beendet auch das X der großen Ansicht. Bei laufender oder angehaltener Pause schließt die große Ansicht nur über Minimieren oder Wischen, und die Pause läuft weiter. Beim erneuten Öffnen SHALL die Vorgabe der aktuellen Pausenart im Bereit-Zustand bereitstehen, nicht die alte Restzeit.

#### Scenario: Nach X erneut öffnen
- **GIVEN** die Vorgabe Normal ist 3:00 und ein mit „Normal“ gestarteter Timer hat 1:00 Restzeit
- **WHEN** der Nutzer „Pause beenden“ tippt und die Timeransicht später erneut öffnet
- **THEN** stehen 3:00 im Bereit-Zustand bereit und eine eventuell geplante Ablaufbenachrichtigung ist entfernt

#### Scenario: Große Ansicht minimieren
- **GIVEN** eine laufende Pause mit 1:20 Restzeit und offener großer Ansicht
- **WHEN** der Nutzer den Pfeil nach unten tippt
- **THEN** schließt die große Ansicht, die Leiste zeigt weiter die Restzeit und die Ablaufbenachrichtigung bleibt geplant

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

### Requirement: Eine Timerwahrheit

Timerzustand (Ausgangsdauer, Zielzeitpunkt oder pausierte Restzeit) MUST lokal pro Training gespeichert werden. App, Live Activity und Benachrichtigung SHALL denselben Zustand verwenden; die Restzeit wird immer aus dem Zielzeitpunkt berechnet.

#### Scenario: Rückkehr aus dem Hintergrund
- **GIVEN** ein 3:00-Timer läuft und die App geht in den Hintergrund
- **WHEN** der Nutzer nach etwa 30 Sekunden zurückkehrt
- **THEN** zeigt die App etwa 2:30 und nicht 3:00

#### Scenario: Prozessende während der Pause
- **GIVEN** ein laufender Timer und die App wird vom System beendet
- **WHEN** der Nutzer die App neu startet
- **THEN** wird der Timer aus dem gespeicherten Zielzeitpunkt mit korrekter Restzeit oder als abgelaufen wiederhergestellt und es entsteht keine doppelte Benachrichtigung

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

### Requirement: Live Activity für Training und Pause

Auf unterstützten iPhones SHALL während eines aktiven Trainings eine Live Activity laufen: ohne Pause mit Trainingszeit seit Start, mit laufender Pause zusätzlich mit Restzeit, nach Ablauf mit 0:00. Workout-Ende, Löschen, Abmelden und Kontowechsel MUST sie beenden.

#### Scenario: Training ohne Pause gesperrt
- **GIVEN** ein aktives Training ohne laufenden Timer
- **WHEN** das iPhone gesperrt wird
- **THEN** zeigt die Live Activity die Trainingszeit seit Start und keinen Pausen-Countdown

#### Scenario: Training beenden
- **GIVEN** eine laufende Live Activity
- **WHEN** der Nutzer das Training beendet
- **THEN** wird die Live Activity beendet und keine Pause mehr angezeigt

#### Scenario: Live Activities deaktiviert
- **GIVEN** der Nutzer hat Live Activities in iOS deaktiviert
- **WHEN** eine Pause gestartet wird
- **THEN** funktionieren In-App-Timer und Benachrichtigung unverändert

### Requirement: Datenschutz der Live Activity

Die Detailanzeige ist standardmäßig aktiv und SHALL Trainingstitel, aktuelle Übung, Position des als Nächstes anstehenden Satzes und, sofern vorhanden, dessen Zielwert aus der Vorwertquelle zeigen – auch während einer Pause. Von Ist-Werten erscheinen nur die Startwerte der Bedienzeile für diesen Satz, nie bereits erfasste Sätze als solche. Ist sie abgeschaltet, DÜRFEN Systemflächen nur Trainings-/Pausenstatus und Zeiten zeigen und keine Bedienzeile.

#### Scenario: Übung nach erfasstem Satz
- **GIVEN** Standardeinstellung, Training „Pull“, Latzug mit drei Sätzen, der erste ist erfasst
- **WHEN** das iPhone gesperrt wird, mit oder ohne laufende Pause
- **THEN** zeigt die Live Activity „Latzug“, „Satz 2 von 3“, den Zielwert des zweiten Satzes aus dem letzten Training (z. B. „Ziel 60 kg × 10“) und die Zeit

#### Scenario: Details abgeschaltet
- **GIVEN** der Nutzer hat „Details auf Sperrbildschirm“ abgeschaltet
- **WHEN** das iPhone gesperrt wird
- **THEN** zeigt die Live Activity nur „Training“ bzw. „Pause“ und die Zeiten, ohne Übungsnamen und ohne Zielwerte

#### Scenario: Detailfreigabe aktiv
- **GIVEN** die Detailanzeige ist aktiv und der Nutzer trainiert Latzug im Training „Pull“ im ersten von drei Sätzen
- **WHEN** das iPhone gesperrt wird
- **THEN** zeigt die Live Activity „Pull“, „Latzug“, „Satz 1 von 3“ und die Zeit; ohne Vorwert erscheint kein Zielwert

#### Scenario: Antippen der Live Activity
- **GIVEN** eine Live Activity eines anderen, inzwischen abgemeldeten Kontos
- **WHEN** der Nutzer sie antippt
- **THEN** öffnet die App den aktuellen Zugangspfad, zeigt keine Daten des alten Kontos und führt keine Mutation aus

#### Scenario: Details abgeschaltet ohne Bedienzeile
- **GIVEN** „Details in Live-Aktivität“ ist aus und ein Satz ist offen
- **WHEN** das iPhone gesperrt wird
- **THEN** zeigt die Live Activity weder Werte noch Tasten

### Requirement: Shortcuts starten den Timer

Ein Tipp auf einen Dauer-Shortcut SHALL den Timer sofort mit dieser Dauer starten; eine pausierte Pause wird dabei ersetzt. Nur solange ein Timer läuft, MUST die Shortcut-Zeile ausgeblendet sein.

#### Scenario: Shortcut tippen
- **GIVEN** die Timeransicht im Zustand bereit
- **WHEN** der Nutzer auf „2:00“ tippt
- **THEN** läuft der Timer mit 2:00 und die Shortcut-Zeile ist ausgeblendet

#### Scenario: Shortcuts beim Pausieren
- **GIVEN** ein laufender Timer
- **WHEN** der Nutzer ihn pausiert
- **THEN** ist die Shortcut-Zeile wieder sichtbar und ein Tipp auf „1:00“ startet eine neue Pause mit 1:00

### Requirement: Timermenü

Die Timeransicht SHALL über einen „…“-Button ein Menü mit „Timersound“, „Timer bearbeiten“ und „Timer automatisch starten“ anbieten. Der Zustand von „Timer automatisch starten“ MUST im Menü sichtbar sein.

#### Scenario: Menü öffnen
- **GIVEN** die Timeransicht
- **WHEN** der Nutzer „…“ tippt
- **THEN** erscheinen die drei Einträge und „Timer automatisch starten“ zeigt, ob es an ist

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

### Requirement: Timerton wählen

Der Nutzer SHALL einen Ablaufton aus einer Liste wählen können; ein Tipp spielt den Ton zur Probe. Der gewählte Ton MUST für die Benachrichtigung „Pause vorbei“ und den Ton der geöffneten App bei Pausenende gelten.

#### Scenario: Ton wählen
- **GIVEN** die Liste „Timersound“
- **WHEN** der Nutzer „Gong“ antippt
- **THEN** ertönt der Gong, „Gong“ ist abgehakt und die nächste Benachrichtigung „Pause vorbei“ sowie der Ton der geöffneten App nutzen den Gong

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

#### Scenario: Vorige Pause bei angehaltener App abgelaufen
- **GIVEN** „Timer automatisch starten“ ist an, eine Pause lief ab, während iOS die App angehalten hatte
- **WHEN** der Nutzer auf dem Sperrbildschirm „Satz erledigt“ tippt
- **THEN** läuft genau eine neue Pause mit der Vorgabe und ihrer Benachrichtigung

### Requirement: Pause erst nach gespeichertem Satz
Der Pausentimer SHALL einen Satz erst nach dessen Speichern übernehmen: Scheitert das Speichern, MUST NOT eine Pause starten oder eine Benachrichtigung geplant werden. „Timer automatisch starten“ und die Pausenvorgaben MUST auch für den ersten Satz nach einem App-Start gelten. Eine erreichte Zielzeit MUST die Live Activity als abgelaufen zeigen, auch wenn die App angehalten war.

#### Scenario: Speichern scheitert
- **GIVEN** ein laufendes Training mit „Timer automatisch starten“
- **WHEN** der Nutzer einen Satz in der App, auf der Uhr oder auf der Live Activity abhakt und das Speichern scheitert
- **THEN** startet keine Pause und keine Benachrichtigung ist geplant
- **AND** „Erneut versuchen“ speichert den Satz, ohne eine Pause nachzuholen

#### Scenario: Speichern gelingt
- **GIVEN** ein laufendes Training mit „Timer automatisch starten“
- **WHEN** der abgehakte Satz gespeichert ist
- **THEN** startet die Pause mit der Vorgabe seiner Satzart

#### Scenario: Erster Satz nach dem App-Start
- **GIVEN** „Timer automatisch starten“ ist an, die Pausenvorgabe „Normal“ ist geändert und die Live Activity ist abgeschaltet
- **WHEN** direkt nach einem App-Start der erste Befehl der Uhr einen Arbeitssatz erfasst
- **THEN** startet die Pause mit der geänderten Vorgabe

#### Scenario: Pause läuft bei angehaltener App ab
- **GIVEN** eine laufende Pause und eine von iOS angehaltene App
- **WHEN** die App nach der Zielzeit weiterläuft
- **THEN** zeigt die Live Activity die Pause als abgelaufen
- **AND** lehnt iOS ein Update ab, weil die Zielzeit währenddessen erreicht wurde, folgt der aktuelle Stand ohne Wartezeit

### Requirement: Kompakte und große Timeransicht

Die kompakte Timerleiste SHALL als Anzeigefenster unten schweben: oben die Segmentskala, darunter der Kicker „Pause · von M:SS“ bzw. „Angehalten“ über dem Countdown und „Als Nächstes“, unten Anhalten/Fortsetzen (⏸/▶), „−15 s“, „+15 s“ und ✕. Ein Stopp-Symbol MUST entfallen. Im Training trägt die Leiste den Glow, in Mitternacht der Pausenbalken den Verlauf. Antippen, Hochziehen oder der Timer-Knopf öffnen die große Ansicht.

#### Scenario: Große Ansicht öffnen
- **GIVEN** keine Pause läuft und der Timer steht auf 3:00
- **WHEN** der Nutzer im Kopf des Trainings „Timer“ tippt
- **THEN** erscheint die große Ansicht mit voller Segmentskala, 3:00, der Signaltaste ▶ „Start“ sowie der Schnellwahl 1:00, 2:00, 3:00 (die gewählte Dauer mit Auswahlfläche und Rahmen statt Umkehrung) und „+“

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

#### Scenario: Glow und Verlauf in Mitternacht
- **GIVEN** die Farbwelt Mitternacht im Dunkelmodus ohne „Kontrast erhöhen“ und eine laufende Pause im Training
- **WHEN** die Pausenleiste erscheint
- **THEN** trägt sie den einzigen Glow des Screens, der Pausenbalken zeigt den Verlauf von Türkis zu Mint, und die Übungskarte darüber trägt keinen Glow

### Requirement: Live-Activity-Layout

Die Sperrbildschirm-Karte SHALL in Hell und Dunkel ein dunkles Anzeigefenster sein und ohne Abschneiden in die von iOS erlaubte Höhe passen: oben App-Icon und Trainingstitel, in der Pause rechts die Trainingszeit; darunter links Pause mit Balken in Signalfarbe, sonst Trainingszeit, rechts Übung, Satzposition mit Satzquadraten und Zielwert; unten die Bedienzeile, sonst „Übung x/y“. Die kompakte Dynamic Island zeigt links Pausenring oder Icon und rechts Countdown oder Trainingszeit.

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

### Requirement: Ablauf in der Timerleiste

Ist die Pause abgelaufen, SHALL sich die Timerleiste einmal umkehren und danach die Kennung „Pause vorbei“ über „0:00“ zeigen, und VoiceOver SHALL es ansagen; der Zustand darf nicht nur über die Farbe erkennbar sein. Der Countdown der Leiste SHALL für VoiceOver ein Button „Pausentimer M:SS, Timer öffnen“ sein.

#### Scenario: Pause läuft ab
- **GIVEN** eine laufende Pause mit 0:01
- **WHEN** sie abläuft
- **THEN** zeigt die Leiste „Pause vorbei“ über „0:00“ und VoiceOver sagt „Pause vorbei“ an

### Requirement: Anpassen nur, solange es wirkt

In der großen Ansicht MUST „−15 s“ und „+15 s“ nach Ablauf deaktiviert sein und in der Leiste beide fehlen, weil sie dann nichts ändern, und für VoiceOver „15 Sekunden weniger“ bzw. „15 Sekunden mehr“ heißen.

#### Scenario: Abgelaufene Pause verlängern
- **GIVEN** die Pause ist abgelaufen und die große Ansicht offen
- **WHEN** der Nutzer „+15 s“ betrachtet
- **THEN** ist der Button ausgegraut und für VoiceOver deaktiviert

#### Scenario: Leiste nach Ablauf
- **GIVEN** die Pause ist abgelaufen und die große Ansicht geschlossen
- **WHEN** der Nutzer die Pausenleiste betrachtet
- **THEN** fehlen „−15 s“ und „+15 s“, ✕ „Pause beenden“ bleibt

### Requirement: Shortcuts bedienbar

Shortcut-Tasten und das Lösch-Minus der Shortcuts SHALL mindestens 44 pt groß sein. Das Umordnen der Shortcuts MUST für VoiceOver über die Aktionen „Nach oben“ und „Nach unten“ gehen.

#### Scenario: Shortcut mit VoiceOver verschieben
- **GIVEN** die Shortcuts 1:00 und 2:00
- **WHEN** VoiceOver bei 2:00 „Nach oben“ ausführt
- **THEN** steht 2:00 vor 1:00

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

### Requirement: Aufbau der großen Timeransicht

Die große Timeransicht SHALL in Hell und Dunkel ein dunkles Anzeigefenster mit Griff sein: großer Countdown, darunter eine Segmentskala mit Zeiger (eine Zelle je 30 s), die Tasten „−15 s“, Anhalten bzw. Fortsetzen (⏸/▶) und „+15 s“ und, solange keine Pause läuft, die Schnellwahl als gleich breite Tasten mit „+“. Bei laufender oder angehaltener Pause minimiert ein Pfeil nach unten die große Ansicht, ohne die Pause zu beenden; die tonale Taste „Pause beenden“ beendet sie ausdrücklich.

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

### Requirement: Pause in der Leiste anpassen

„−15 s“ links von „+15 s“ in gleicher Tastenform SHALL die Restzeit direkt in der Leiste ändern, ohne die große Ansicht zu öffnen; VoiceOver nennt sie „15 Sekunden weniger“ bzw. „15 Sekunden mehr“. „−15 s“ MUST die Restzeit nie unter 0 setzen: Bei weniger als 15 s läuft die Pause ab.

#### Scenario: Pause in der Leiste kürzen
- **GIVEN** eine laufende Pause mit 2:15 Restzeit im Training
- **WHEN** der Nutzer in der Pausenleiste „−15 s“ tippt
- **THEN** zeigt die Leiste 2:00, ohne die große Ansicht zu öffnen

#### Scenario: Kürzen geht nie unter 0
- **GIVEN** eine laufende oder angehaltene Pause mit 0:10 Restzeit
- **WHEN** der Nutzer in der Pausenleiste „−15 s“ tippt
- **THEN** ist die Pause mit 0:00 abgelaufen, und „−15 s“ und „+15 s“ fehlen

### Requirement: Als Nächstes in der Pausenleiste

Rechts neben dem Countdown SHALL die Kennung „Als Nächstes“ über Übung und Satz und den Werten („95 kg × 8“) stehen: eingetragene Werte, sonst die angezeigten Platzhalter des Satzes (Vorschlag oder Vorwert). Ab Textgröße 1,3 steht „Als Nächstes · Übung · Satz“ ohne Werte als Zeile unter dem Countdown. VoiceOver liest es als ein Element.

#### Scenario: Als Nächstes neben der Restzeit
- **GIVEN** eine laufende Pause, der nächste offene Satz ist Kniebeuge Satz 2 mit Vorwert 95 kg × 8, Textgröße unter 1,3
- **WHEN** die Pausenleiste erscheint
- **THEN** steht rechts neben „1:24“ die Kennung „ALS NÄCHSTES“ über „Kniebeuge · Satz 2“ und „95 kg × 8“, und VoiceOver liest „Als Nächstes: Kniebeuge, Satz 2, 95 Kilogramm mal 8“

#### Scenario: Als Nächstes bei großer Schrift
- **GIVEN** dieselbe Pause bei Textgröße 1,3 oder größer
- **WHEN** die Pausenleiste erscheint
- **THEN** steht „Als Nächstes · Kniebeuge · Satz 2“ unter der Restzeit ohne Gewicht und Wiederholungen, und nichts läuft über

#### Scenario: Als Nächstes bei aktivem Vorschlag
- **GIVEN** eine laufende Pause, der nächste offene Satz ist Bankdrücken Satz 1 mit dem Vorschlag 92,5 kg × 6, die letzte Einheit war 90 kg × 12
- **WHEN** die Pausenleiste erscheint
- **THEN** steht dort „92,5 kg × 6“, nicht „90 kg × 12“

### Requirement: Pausenleiste bei großer Schrift

Kennungen, „Als Nächstes“ und die Beschriftungen „−15 s“ und „+15 s“ SHALL mit der Textgröße bis zum 1,5-fachen wachsen; die Beschriftungen MUST NOT in ihre Taste schrumpfen. Der Countdown ist eine Anzeige, bis 1,3 gekappt und nie kleiner als bei Textgröße 1. Passen die Tasten nicht in eine Reihe, stehen „−15 s“ und „+15 s“ gleich breit in einer eigenen Reihe darunter. Auf 320 pt läuft bei 1,3 und 2,0 nichts über.

#### Scenario: Beschriftungen wachsen mit
- **GIVEN** eine laufende Pause bei Textgröße 2,0
- **WHEN** die Pausenleiste erscheint
- **THEN** sind „−15 s“, „+15 s“ und „Kniebeuge · Satz 2“ 1,5-mal so groß wie bei Textgröße 1, und „−15 s“ und „+15 s“ sind gleich groß

#### Scenario: Bedienzeile teilt sich auf
- **GIVEN** eine laufende Pause auf 320 pt bei Textgröße 2,0
- **WHEN** die Pausenleiste erscheint
- **THEN** stehen Anhalten und ✕ in der ersten Reihe, „−15 s“ und „+15 s“ halbe-halbe darunter, alle Tasten vollständig im Bild und tippbar

#### Scenario: Eine Reihe bei normaler Schrift
- **GIVEN** eine laufende Pause auf 393 pt bei Textgröße 1
- **WHEN** die Pausenleiste erscheint
- **THEN** stehen Anhalten, „−15 s“, „+15 s“ und ✕ in einer Reihe

### Requirement: Zwei Pausenvorgaben

Die App SHALL zwei globale Pausenvorgaben führen: Aufwärmen (Standard 2:00) und Normal (Standard 3:00), je 5 Sekunden bis 30 Minuten. Sie gelten für alle Übungen und Pläne, sind über den Sync auf allen Geräten des Kontos gleich und MUST ohne gespeicherten Wert die Standardwerte zeigen. Sie sind Vorgaben, keine Messung absolvierter Pausen.

#### Scenario: Neues Konto
- **GIVEN** ein Konto ohne gespeicherte Pausenvorgaben
- **WHEN** der Nutzer die große Timeransicht öffnet
- **THEN** zeigen die Schnellstarts „Aufwärmen · 2:00“ und „Normal · 3:00“, und es wartet keine Änderung im Sync

### Requirement: Schnellstarts Aufwärmen und Normal

Die große Timeransicht SHALL, solange keine Pause läuft, über den freien Shortcuts eine eigene Gruppe mit „Aufwärmen · M:SS“ und „Normal · M:SS“ mit der jeweils aktuellen Vorgabe zeigen. Ein Tipp MUST sofort eine Pause mit dieser Vorgabe starten, ohne dass ein Satz erfasst sein muss und ohne Workout-Sätze anzulegen. Angehalten ersetzt ein Tipp die Pause. Die Beschriftungen bleiben auch bei gleicher Dauer verschieden; die Shortcuts bleiben unabhängig.

#### Scenario: Aufwärmpause ohne Satz
- **GIVEN** die Vorgaben 2:00 und 3:00 und kein Satz ist erfasst
- **WHEN** der Nutzer „Aufwärmen · 2:00“ tippt
- **THEN** läuft eine Pause mit 2:00, und das Training enthält keinen neuen Satz

#### Scenario: Normale Pause
- **GIVEN** die Vorgabe Normal ist 3:00
- **WHEN** der Nutzer „Normal · 3:00“ tippt
- **THEN** läuft eine Pause mit 3:00

#### Scenario: Während der Pause ausgeblendet
- **GIVEN** eine laufende Pause und die große Ansicht ist offen
- **WHEN** der Nutzer die Ansicht betrachtet
- **THEN** sind weder die Schnellstarts noch die Shortcuts sichtbar

#### Scenario: Große Schrift
- **GIVEN** die Textgröße 1,3 oder 2
- **WHEN** der Nutzer die große Ansicht im Bereit-Zustand öffnet
- **THEN** stehen die beiden Schnellstarts untereinander, jeder mindestens 44 pt hoch, VoiceOver nennt Art und Dauer, und nichts läuft über

### Requirement: Pausenzeiten bearbeiten

Das Sheet „Timer bearbeiten“ SHALL vor der Shortcut-Verwaltung eine Gruppe „Pausenzeiten“ mit je einer Zeile Aufwärmen und Normal (M:SS) zeigen; Antippen öffnet die Dauerwahl im selben Sheet. „Speichern“ MUST die Werte lokal sofort speichern und zum Sync vormerken, „Abbrechen“ verwirft den Entwurf. Der Hinweis lautet „Gilt auf allen Geräten. Änderungen am laufenden Timer gelten nur für diese Pause.“ Ein Fehler lässt den Entwurf mit Wiederholen stehen.

#### Scenario: Offline ändern
- **GIVEN** das Gerät ist offline und die Vorgaben sind 2:00 und 3:00
- **WHEN** der Nutzer Aufwärmen auf 1:30 stellt und „Speichern“ tippt
- **THEN** zeigt der Schnellstart „Aufwärmen · 1:30“, die Gruppe weist die Änderung als noch nicht synchronisiert aus, und nach einem Neustart ist 1:30 weiter gespeichert

#### Scenario: Abbrechen
- **GIVEN** der Nutzer hat im Editor Normal auf 4:00 gestellt
- **WHEN** er „Abbrechen“ tippt
- **THEN** bleibt die Vorgabe Normal unverändert, und keine Änderung wartet im Sync

### Requirement: Pausenkontext und Vorgabe

Der Timer SHALL die nächste Pausenart lokal mit dem Timerzustand führen: zuletzt bewusst gewählter Schnellstart oder zuletzt neu erfasste Satzart, sonst Normal. Im Bereit-Zustand MUST die Vorgabe dieser Art bereitstehen. ±15 s und Shortcuts gelten nur für die eine Pause. Eine geänderte Vorgabe, auch aus dem Sync, MUST eine laufende, angehaltene oder abgelaufene Pause samt Benachrichtigung unverändert lassen. Alte gespeicherte Timerzustände ohne Pausenart laden als Normal.

#### Scenario: Verlängerung gilt nur einmal
- **GIVEN** die Vorgabe Normal ist 3:00 und der Nutzer startet „Normal“ und tippt +15 s
- **WHEN** die Pause endet und er die Timeransicht wieder öffnet
- **THEN** stehen wieder 3:00 bereit

#### Scenario: Sync während der Pause
- **GIVEN** eine laufende Pause mit 1:10 Restzeit nach „Normal · 3:00“
- **WHEN** der Sync die Vorgabe Normal auf 4:00 ändert
- **THEN** läuft die Pause mit unveränderter Restzeit und Benachrichtigung weiter, und nach ihrem Ende stehen 4:00 bereit

#### Scenario: Alter Timerzustand
- **GIVEN** ein vor dem Update gespeicherter laufender Timer ohne Pausenart
- **WHEN** die App neu startet
- **THEN** läuft die Pause unverändert weiter, und danach steht die Vorgabe Normal bereit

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

### Requirement: Trainingsvorgaben im Konto

Neben den Pausenvorgaben SHALL das Konto die Trainingsvorgaben „Vorschläge als Vorwerte“ und „Vorschlag-Hinweis anzeigen“ führen, beide standardmäßig an. Sie werden wie die Pausenvorgaben gespeichert und synchronisiert. Ohne gespeicherten Stand gelten beide als an. Eine Änderung MUST nur die genannten Werte ändern; ein Schreiben nur der Pausenvorgaben, etwa von einer älteren App, MUST beide unverändert lassen.

#### Scenario: Ohne gespeicherten Stand
- **GIVEN** ein Konto ohne gespeicherte Pausen- und Trainingsvorgaben
- **WHEN** die App das Trainingsmenü zeigt oder der Server die Vorgaben liest
- **THEN** sind beide Schalter an, und es wartet keine Änderung im Sync

#### Scenario: Zweites Gerät
- **GIVEN** der Nutzer schaltet auf dem Telefon „Vorschlag-Hinweis anzeigen“ aus
- **WHEN** ein zweites Gerät desselben Kontos synchronisiert oder die App neu startet
- **THEN** ist der Schalter dort ebenfalls aus, und „Vorschläge als Vorwerte“ bleibt an

#### Scenario: Ältere App ändert nur Pausen
- **GIVEN** „Vorschläge als Vorwerte“ ist aus gespeichert
- **WHEN** eine App mit Protokoll 12 nur die normale Pause auf 240 Sekunden ändert
- **THEN** speichert der Server 240 Sekunden, und „Vorschläge als Vorwerte“ bleibt aus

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

### Requirement: Bedienzeile der Live Activity

Mit Details und offenem Satz SHALL die Karte und die erweiterte Dynamic Island unten eine Bedienzeile zeigen: je Wert „−“, Wert mit Einheit und „+“, dazu als Signaltaste „Satz erledigt“ (Haken). Ohne vollständige Startwerte MUST dort „Werte in Gainer eintragen“ stehen, ohne offenen Satz „Alle Sätze erledigt“. Ab Schriftgröße XXL entfallen Titelzeile, Zielwert und Balken; die Tasten bleiben. VoiceOver MUST jede Taste mit Wert und Wirkung lesen.

#### Scenario: Kraftsatz in der Pause
- **GIVEN** Details aktiv, Bankdrücken Satz 2 von 4 mit Startwerten 80 kg und 8 Wdh., eine Pause läuft
- **WHEN** das iPhone gesperrt ist
- **THEN** zeigt die Karte unten „80 Kg“ und „8 Wdh.“ je mit „−“ und „+“ und den Haken, darüber Pause, Übung und Satzposition

#### Scenario: Kein Startwert
- **GIVEN** der nächste offene Satz gehört zu einer Übung, die nie eingetragen wurde
- **WHEN** das iPhone gesperrt ist
- **THEN** steht unten „Werte in Gainer eintragen“ ohne Tasten, und ein Tipp öffnet das Training

#### Scenario: Alle Sätze erledigt
- **GIVEN** der letzte offene Satz ist erfasst
- **WHEN** der Nutzer den Sperrbildschirm ansieht
- **THEN** steht unten „Alle Sätze erledigt“ ohne Tasten

#### Scenario: Große Schrift
- **GIVEN** die Schriftgröße XXL oder größer
- **WHEN** die Karte einen offenen Satz zeigt
- **THEN** sind Übung, Zeit, Satzposition, Werte und alle Tasten ohne Abschneiden sichtbar, Titelzeile, Zielwert und Balken fehlen

#### Scenario: VoiceOver
- **GIVEN** VoiceOver ist aktiv und die Karte zeigt 80 kg
- **WHEN** der Fokus auf „−“ beim Gewicht liegt
- **THEN** liest VoiceOver „Gewicht verringern, 80 Kilogramm“
