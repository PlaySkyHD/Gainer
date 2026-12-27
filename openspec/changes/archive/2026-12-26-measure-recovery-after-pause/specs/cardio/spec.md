## MODIFIED Requirements

### Requirement: Erholungspuls

Nach dem Beenden einer laufenden Einheit mit Pulssignal SHALL die App 60 s weiter messen und den Pulsabfall speichern. Die Dauer der Einheit MUST beim Beenden enden. Die Erholung MUST überspringbar sein. Wird eine pausierte Einheit beendet, MUST die Messung ab Pausenbeginn zählen und Pulswerte aus der Pause einbeziehen; ist das Fenster vorbei, MUST die App sofort auswerten, sonst SHALL der Beenden-Dialog der App ab 60 s Dauer „Erholung messen“ und „Ohne Messung beenden“ anbieten.

#### Scenario: Erholung gemessen
- **GIVEN** Ø-Puls 152 in den letzten 10 s vor dem Beenden
- **WHEN** der Puls 60 s später bei 124 liegt
- **THEN** zeigt die Detailansicht „Erholung −28 bpm in 1 min“

#### Scenario: Übersprungen
- **GIVEN** die Erholungsanzeige läuft
- **WHEN** der Nutzer „Überspringen“ tippt
- **THEN** ist die Einheit ohne Erholungswerte gespeichert

#### Scenario: Beenden kurz nach dem Pausieren
- **GIVEN** eine seit 20 s pausierte Einheit mit Pulssignal
- **WHEN** der Nutzer „Beenden“ und dann „Erholung messen“ tippt
- **THEN** läuft die Erholungsanzeige mit 40 s Restzeit und speichert danach den Pulsabfall seit Pausenbeginn

#### Scenario: Aus der Pause ohne Messung beenden
- **GIVEN** eine seit 20 s pausierte Einheit mit Pulssignal
- **WHEN** der Nutzer „Beenden“ und dann „Ohne Messung beenden“ tippt
- **THEN** ist die Einheit ohne Erholungswerte gespeichert und die Detailansicht öffnet sich

#### Scenario: Beenden nach langer Pause
- **GIVEN** eine seit 10 min pausierte Einheit mit Ø-Puls 151 vor der Pause und 120 eine Minute nach Pausenbeginn
- **WHEN** der Nutzer sie beendet
- **THEN** zeigt die Detailansicht ohne Wartezeit „Erholung −31 bpm in 1 min“

### Requirement: Beenden in der Pause

Beendet der Nutzer eine pausierte Einheit, MUST ihr Ende der Beginn der offenen Pause sein; die offene Pause wird nicht gespeichert. Die Erholung MUST nach „Erholungspuls“ ab diesem Ende zählen. Der Kurz-Check unter 60 s MUST mit aktiver Zeit rechnen.

#### Scenario: Beenden nach einer Pause von 3 Minuten
- **GIVEN** eine Einheit mit Pulssignal, die nach 20:00 aktiver Zeit seit 3 min pausiert
- **WHEN** der Nutzer „Beenden“ tippt und bestätigt
- **THEN** ist die Einheit mit Ende zum Pausenbeginn, Dauer 20:00 und dem Pulsabfall der ersten Minute ab Pausenbeginn gespeichert

#### Scenario: Kurze aktive Zeit
- **GIVEN** eine Einheit mit 40 s aktiver Zeit und einer Pause von 2 min
- **WHEN** der Nutzer „Beenden“ tippt
- **THEN** fragt die App, ob die Einheit verworfen oder gespeichert werden soll
