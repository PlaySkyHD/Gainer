## ADDED Requirements

### Requirement: Cardio pausieren und fortsetzen

Während einer laufenden Einheit SHALL die Live-Ansicht „Pause“ als neutrale Taste über „Beenden“ zeigen. Pausiert MUST die Dauer stillstehen, unter dem Titel „Pausiert · seit m:ss“ stehen und „Fortsetzen“ die Signaltaste sein; Fortsetzen setzt die Dauer am selben Wert fort. Der Zustand MUST ohne Farbe erkennbar, für VoiceOver beschriftet und nach einem App-Neustart erhalten sein. Während der Erholung gibt es keine Pause.

#### Scenario: Pausieren und fortsetzen
- **GIVEN** eine laufende Einheit mit 12:30 aktiver Dauer
- **WHEN** der Nutzer „Pause“ tippt, 1:00 wartet und „Fortsetzen“ tippt
- **THEN** steht während der Pause 12:30 und „Pausiert · seit 1:00“, danach läuft die Dauer ab 12:30 weiter

#### Scenario: App in der Pause beendet
- **GIVEN** eine pausierte Einheit mit 18:20 aktiver Dauer
- **WHEN** iOS die App beendet und der Nutzer sie neu öffnet
- **THEN** ist die Einheit weiter pausiert und zeigt 18:20

#### Scenario: Laufende Karte in der Pause
- **GIVEN** eine pausierte Einheit mit 18:20 aktiver Dauer und Puls 112
- **WHEN** der Nutzer den Trainings-Tab öffnet
- **THEN** zeigt die laufende Karte „Cardio pausiert · 18:20 · 112 bpm“

#### Scenario: Keine Pause in der Erholung
- **GIVEN** die Erholungsmessung nach dem Beenden läuft
- **WHEN** der Nutzer die Live-Ansicht ansieht
- **THEN** gibt es keine Taste „Pause“

### Requirement: Aktive Dauer einer Einheit

Die Dauer einer Cardio-Einheit MUST überall die aktive Zeit sein: Ende minus Start abzüglich aller gespeicherten Pausen; Start und Ende bleiben Uhrzeiten. Das gilt für Tagebuch, Kalender, Detail, Wochenstatistik, Fortschritt und Heatmap. Die Detailansicht SHALL mit Pausen zusätzlich die Zeile „Pausen“ mit Anzahl und Summe zeigen; ohne Pause fehlt sie.

#### Scenario: Einheit mit einer Pause
- **GIVEN** eine Einheit von 25:00 Uhrzeit mit einer Pause von 2:20
- **WHEN** der Nutzer Tagebuch und Detail öffnet
- **THEN** steht dort als Dauer 22:40 bzw. 23 min und im Detail „Pausen 1 · 2:20“

#### Scenario: Einheit ohne Pause
- **GIVEN** eine Einheit von 30:00 ohne Pause
- **WHEN** der Nutzer das Detail öffnet
- **THEN** ist die Dauer 30:00 und es gibt keine Zeile „Pausen“

### Requirement: Pausen in Kennzahlen und Pulskurve

Der Puls MUST in der Pause weiter aufgezeichnet werden. Ein Intervall gilt als pausiert, wenn sein Beginn in einer Pause `[Beginn, Ende)` liegt. Pausierte Intervalle MUST in der Pulskurve grau hinterlegt und gestrichelt erscheinen und MUST NOT in Ø-Puls, Max-Puls und Zeit im Zielbereich zählen. Phasen gelten in aktiver Zeit. RR-Werte aus der Pause MUST fehlen. App und Server MUST gleich rechnen.

#### Scenario: Puls in der Pause
- **GIVEN** Intervall 5 s, Zielbereich 120–140, Pulsreihe 130, 170, 125 und eine Pause von 5 bis 10 s
- **WHEN** die Kennzahlen berechnet werden
- **THEN** ist Ø 127,5 bpm, Max 130 bpm und Zeit im Zielbereich 10 s, und die Kurve zeigt 170 gestrichelt im grauen Band

#### Scenario: Phasen nach einer Pause
- **GIVEN** Phase 1 (0–5 s, Ziel 110–130) und Phase 2 (5–10 s, Ziel 150–170), Intervall 5 s, Werte 120, 100 und 160 und eine Pause von 5 bis 10 s
- **WHEN** die Kennzahlen berechnet werden
- **THEN** gilt für den Wert 160 Phase 2, und die Zeit im Zielbereich ist 10 s

### Requirement: Beenden in der Pause

Beendet der Nutzer eine pausierte Einheit, MUST ihr Ende der Beginn der offenen Pause sein; die offene Pause wird nicht gespeichert. Die Erholungsmessung MUST entfallen, die Erholungswerte bleiben leer. Der Kurz-Check unter 60 s MUST mit aktiver Zeit rechnen.

#### Scenario: Beenden nach einer Pause von 3 Minuten
- **GIVEN** eine Einheit, die nach 20:00 aktiver Zeit seit 3 min pausiert
- **WHEN** der Nutzer „Beenden“ tippt
- **THEN** ist die Einheit mit Ende zum Pausenbeginn, Dauer 20:00 und ohne Erholungswerte gespeichert

#### Scenario: Kurze aktive Zeit
- **GIVEN** eine Einheit mit 40 s aktiver Zeit und einer Pause von 2 min
- **WHEN** der Nutzer „Beenden“ tippt
- **THEN** fragt die App, ob die Einheit verworfen oder gespeichert werden soll

### Requirement: Live-Funktionen in der Pause

In der Pause MUST der Zonenalarm schweigen; Aufwärmen, Phasen-Countdown, Phasenwechsel und Intervallansagen MUST stillstehen. Nach dem Fortsetzen MUST der Alarm die 15-s-Karenz neu beginnen. Bei eingeschalteten Sprachansagen MUST die App „Pausiert.“ bzw. „Weiter.“ sagen. Die Live Activity MUST „Pausiert“ mit stehender Dauer zeigen, auch bei gesperrtem Display, und danach ab dem aktiven Wert weiterlaufen.

#### Scenario: Kein Alarm in der Pause
- **GIVEN** Zielbereich 125–140, Aufwärmzeit vorbei, und die Einheit ist pausiert
- **WHEN** der Puls 30 s unter 125 liegt
- **THEN** erscheint kein Alarm

#### Scenario: Karenz nach dem Fortsetzen
- **GIVEN** eine pausierte Einheit mit Puls 100 bei Ziel 125–140
- **WHEN** der Nutzer fortsetzt und der Puls 10 s später bei 130 liegt
- **THEN** erscheint kein Alarm „Puls zu niedrig“

#### Scenario: Ansagen bei Pause
- **GIVEN** Sprachansagen sind an
- **WHEN** der Nutzer pausiert und später fortsetzt
- **THEN** sagt die App „Pausiert.“ und danach „Weiter.“

#### Scenario: Live Activity pausiert
- **GIVEN** eine Einheit mit Live Activity und 18:20 aktiver Dauer bei gesperrtem Display
- **WHEN** der Nutzer pausiert
- **THEN** zeigt die Live Activity „Pausiert“ und 18:20, ohne dass die Dauer weiterläuft

### Requirement: Pausen im Sync-Vertrag

Die Cardio-Einheit SHALL ein optionales Feld `pauses` tragen: Liste von Beginn- und Ende-Offset in ganzen Sekunden ab Start. Das Backend MUST mit `validation_failed` ablehnen, wenn Pausen unsortiert sind, sich überlappen, außerhalb von `0 < Beginn < Ende ≤ Ende − Start` liegen, mehr als 200 sind oder keine aktive Zeit bleibt. Ohne `pauses` MUST es gespeicherte Pausen behalten; eine leere Liste heißt keine Pausen.

#### Scenario: Überlappende Pausen
- **GIVEN** Pausen 60–120 s und 100–180 s
- **WHEN** die App die Einheit sendet
- **THEN** lehnt der Server mit `validation_failed` ab

#### Scenario: Alte App ändert die Distanz
- **GIVEN** eine gespeicherte Einheit mit einer Pause
- **WHEN** eine App-Version ohne Pausen die Distanz ändert
- **THEN** behält die Einheit ihre Pause

#### Scenario: Pausen eines anderen Nutzers
- **GIVEN** Nutzer A hat eine Einheit mit Pause
- **WHEN** Nutzer B seine Einheiten abruft
- **THEN** enthält die Antwort keine Einheit und keine Pause von A

### Requirement: Pause von der Uhr

Mit der Uhr als Quelle SHALL die Uhr „Pause“ bzw. „Fortsetzen“ über „Beenden“ anbieten und pausiert „Pausiert“ mit stehender Dauer zeigen. Pause und Fortsetzen von der Uhr MUST wie auf dem iPhone wirken; das iPhone bleibt Quelle des Zustands und verwirft Befehle mit fremder Session-ID oder unpassendem Zustand. Ist das iPhone nicht erreichbar, MUST beides deaktiviert sein. Der Puls der Uhr MUST in der Pause weiter ankommen.

#### Scenario: Pause auf der Uhr
- **GIVEN** eine laufende Einheit mit der Uhr als Quelle
- **WHEN** der Nutzer auf der Uhr „Pause“ tippt
- **THEN** ist die Einheit auf iPhone und Uhr pausiert, die Uhr bietet „Fortsetzen“, und ihr Puls kommt weiter an

#### Scenario: Pause für eine andere Einheit
- **GIVEN** die Uhr sendet „Pause“ mit der Session-ID einer beendeten Einheit
- **WHEN** das iPhone den Befehl empfängt
- **THEN** bleibt die laufende Einheit unverändert

#### Scenario: iPhone nicht erreichbar
- **GIVEN** eine laufende Einheit, und das iPhone ist nicht erreichbar
- **WHEN** die Uhr die Einheit zeigt
- **THEN** ist „Pause“ deaktiviert

### Requirement: Pausen im Apple-Health-Export

Der Export einer Einheit mit Pausen MUST je Pause ein Pause- und ein Fortsetzen-Ereignis schreiben; die Workout-Dauer MUST die aktive Zeit sein und die Pulsproben vollständig bleiben. Die Pausen MUST in den Inhaltsvergleich gegen Dubletten einfließen.

#### Scenario: Export mit Pause
- **GIVEN** eine Einheit von 25:00 mit einer Pause von 2:20
- **WHEN** sie nach Apple Health exportiert wird
- **THEN** hat das Workout ein Pause- und ein Fortsetzen-Ereignis und die Dauer 22:40, und ein erneuter Export erzeugt keine Dublette

## MODIFIED Requirements

### Requirement: Cardio-Einheit starten und beenden

Der Nutzer SHALL im Trainings-Tab eine Cardio-Einheit starten können, unabhängig von Trainingsplänen und einem aktiven Krafttraining. Das Start-Sheet MUST eine Zeile „Gerät“ zeigen, vorbelegt mit der zuletzt genutzten Sportart (lokal, Standard Rad-Ergometer); Vorlagen bleiben geräteunabhängig. Es MUST höchstens eine laufende Einheit geben. Beim Beenden MUST sie mit Sportart, Start, Ende, Zielbereich, Pulsreihe, RR-Intervallen und Pausen gespeichert werden.

#### Scenario: Einheit nach dem Krafttraining
- **GIVEN** ein aktives Krafttraining „Push“
- **WHEN** der Nutzer „Cardio starten“ wählt und mit Zielbereich 125–140 bpm startet
- **THEN** läuft die Cardio-Einheit, das Krafttraining bleibt aktiv

#### Scenario: Gerät wählen
- **GIVEN** zuletzt wurde „Rad-Ergometer“ genutzt
- **WHEN** der Nutzer im Start-Sheet unter „Gerät“ „Laufen“ wählt und „Zone 2 – 30 min“ startet
- **THEN** läuft eine Laufeinheit mit der Vorlage, und das nächste Start-Sheet ist mit „Laufen“ vorbelegt

#### Scenario: Zweite Einheit
- **GIVEN** eine laufende Cardio-Einheit
- **WHEN** der Nutzer erneut „Cardio starten“ wählt
- **THEN** öffnet die App die laufende Einheit statt eine zweite zu starten

#### Scenario: Sehr kurze Einheit
- **GIVEN** eine Einheit mit 40 s aktiver Zeit
- **WHEN** der Nutzer „Beenden“ tippt
- **THEN** fragt die App, ob die Einheit verworfen oder gespeichert werden soll

### Requirement: Zielbereich und Zonenalarm

Der Nutzer SHALL einen Zielbereich von–bis in bpm (40–230, von < bis) vor und während der Einheit festlegen können. Liegt der Puls nach der Aufwärmzeit (aktive Zeit) länger als 15 s außerhalb, MUST eine Benachrichtigung mit Ton erscheinen, auch bei gesperrtem Display. Bleibt der Puls außerhalb, MUST sie sich höchstens alle 60 s wiederholen.

#### Scenario: Zu hoch
- **GIVEN** Zielbereich 125–140, Aufwärmzeit vorbei
- **WHEN** der Puls 16 s lang über 140 liegt
- **THEN** erscheint „Puls zu hoch: 146 bpm (Ziel 125–140)“ mit Ton

#### Scenario: Kurzer Ausreißer
- **GIVEN** Zielbereich 125–140
- **WHEN** der Puls 10 s über 140 liegt und dann wieder bei 135
- **THEN** erscheint keine Benachrichtigung

#### Scenario: Rückkehr
- **GIVEN** ein Alarm „Puls zu niedrig“ wurde gezeigt
- **WHEN** der Puls wieder im Zielbereich liegt
- **THEN** erscheint „Wieder im Zielbereich“ ohne Ton

#### Scenario: Aufwärmen
- **GIVEN** Aufwärmzeit 3 min und Zielbereich 125–140
- **WHEN** der Puls in der zweiten aktiven Minute bei 100 liegt, auch wenn seit dem Start wegen einer Pause mehr als 3 min vergangen sind
- **THEN** erscheint kein Alarm

#### Scenario: Zielbereich ändern
- **GIVEN** eine laufende Einheit mit 125–140
- **WHEN** der Nutzer den Bereich auf 130–145 ändert
- **THEN** gilt ab sofort 130–145 für Alarm und Anzeige, und die gespeicherte Einheit enthält 130–145

### Requirement: Erholungspuls

Nach dem Beenden einer laufenden Einheit mit Pulssignal SHALL die App 60 s weiter messen und den Pulsabfall speichern. Die Dauer der Einheit MUST beim Beenden enden. Die Erholung MUST überspringbar sein. Wird eine pausierte Einheit beendet, MUST die Erholungsmessung entfallen.

#### Scenario: Erholung gemessen
- **GIVEN** Ø-Puls 152 in den letzten 10 s vor dem Beenden
- **WHEN** der Puls 60 s später bei 124 liegt
- **THEN** zeigt die Detailansicht „Erholung −28 bpm in 1 min“

#### Scenario: Übersprungen
- **GIVEN** die Erholungsanzeige läuft
- **WHEN** der Nutzer „Überspringen“ tippt
- **THEN** ist die Einheit ohne Erholungswerte gespeichert

### Requirement: Sprachansagen

Sind Sprachansagen eingeschaltet, SHALL die App Zonenalarme, Phasenwechsel und im gewählten Intervall aktiver Zeit Dauer und Puls auf Deutsch ansagen und andere Audiowiedergabe währenddessen leiser stellen. Standardmäßig MUST die Funktion aus sein.

#### Scenario: Musik läuft
- **GIVEN** Sprachansagen an und Musik läuft
- **WHEN** der Puls 16 s über dem Ziel liegt
- **THEN** wird die Musik leiser, die App sagt „Puls 146, über dem Ziel. Etwas langsamer.“ und die Musik wird wieder lauter

#### Scenario: Intervallansage
- **GIVEN** Sprachansagen alle 5 Minuten und eine Pause von 2 Minuten
- **WHEN** 10 aktive Minuten vergangen sind
- **THEN** sagt die App „10 Minuten, Puls 134.“

### Requirement: Watch-App während Cardio

Startet auf dem iPhone eine Cardio-Einheit mit der Uhr als Quelle, MUST die Gainer-Watch-App automatisch starten und eine Workout-Sitzung mit Live-Puls führen. Die Uhr SHALL Puls, Zone und aktive Dauer der laufenden Einheit zeigen und „Pause“ bzw. „Fortsetzen“ sowie „Beenden“ anbieten; Distanz gibt es nicht. Starten nur auf der Uhr MUST NOT möglich sein. Während der Erholungsmessung MUST die Uhr weiter Puls liefern.

#### Scenario: Start auf dem iPhone
- **GIVEN** die Uhr ist als Quelle gemerkt
- **WHEN** der Nutzer auf dem iPhone eine Einheit „Laufen“ startet
- **THEN** startet die Watch-App, zeigt Puls, Zone und Dauer, und das iPhone erhält ihre Pulswerte

### Requirement: Beenden von der Uhr

„Beenden“ von der Uhr MUST eine Cardio-Einheit ab 60 s aktiver Dauer ohne Nachfrage speichern; unter 60 s MUST das iPhone seine übliche Frage (verwerfen oder speichern) zeigen. Befehle mit der Session-ID einer anderen Einheit MUST verworfen werden.

#### Scenario: Beenden nach 20 Minuten
- **GIVEN** eine laufende Einheit von 20 min mit der Uhr als Quelle
- **WHEN** der Nutzer auf der Uhr „Beenden“ tippt
- **THEN** speichert das iPhone die Einheit ohne Nachfrage, und die Erholung läuft mit Pulswerten der Uhr

#### Scenario: Beenden nach 30 Sekunden
- **GIVEN** eine laufende Einheit von 30 s mit der Uhr als Quelle
- **WHEN** der Nutzer auf der Uhr „Beenden“ tippt
- **THEN** öffnet das iPhone die Live-Ansicht und fragt, ob die kurze Einheit verworfen oder gespeichert werden soll

#### Scenario: Befehl für eine andere Einheit
- **GIVEN** die Uhr sendet „Beenden“ mit der Session-ID einer schon beendeten Einheit
- **WHEN** das iPhone den Befehl empfängt
- **THEN** bleibt die laufende Einheit unverändert
