# cardio Specification

## Purpose
Cardio-Einheiten auf Rad-Ergometer, Laufband, Rudergerät und weiteren Geräten mit Bluetooth-Pulsgurt: Zielbereich und Zonenalarm, Intervall-Vorlagen, Sprachansagen, Live Activity, Kennzahlen, HRV, Wochenstatistik und Export nach Apple Health.

## Requirements

### Requirement: Cardio-Einheit starten und beenden

Der Nutzer SHALL im Trainings-Tab eine Cardio-Einheit starten können, unabhängig von Trainingsplänen und einem aktiven Krafttraining. Das Start-Sheet MUST eine Zeile „Gerät“ zeigen, ohne Cardio-Block vorbelegt mit der zuletzt genutzten Sportart (lokal, Standard Rad-Ergometer). Es MUST höchstens eine laufende Einheit geben. Beim Beenden MUST sie mit Sportart, Start, Ende, Zielbereich, Pulsreihe, RR-Intervallen und Pausen gespeichert werden.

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

### Requirement: Pulsgurt verbinden

Die App SHALL Pulsgurte mit dem Bluetooth-Heart-Rate-Service finden, verbinden und den zuletzt genutzten Gurt merken. Nach einem Verbindungsabbruch MUST sie ohne Zutun neu verbinden. Ist Bluetooth aus oder nicht erlaubt, MUST sie den Grund und einen Weg in die Einstellungen zeigen.

#### Scenario: Polar H10 koppeln
- **GIVEN** eine angelegte Polar H10 in Reichweite
- **WHEN** der Nutzer „Gurt suchen“ tippt und „Polar H10 1A2B3C4D“ wählt
- **THEN** zeigt die App den Live-Puls und beim nächsten Start ist dieser Gurt vorausgewählt

#### Scenario: Signal kurz weg
- **GIVEN** eine laufende Einheit mit verbundenem Gurt
- **WHEN** die Verbindung 20 s abbricht und der Gurt wieder sendet
- **THEN** verbindet die App neu, die Pulsreihe enthält für die Lücke 0-Werte und die Einheit läuft weiter

#### Scenario: Bluetooth aus
- **GIVEN** Bluetooth ist ausgeschaltet
- **WHEN** der Nutzer „Gurt suchen“ tippt
- **THEN** erklärt die App, dass Bluetooth aus ist, und startet keine Suche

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

### Requirement: Kennzahlen und HRV

Die App SHALL für jede Einheit Dauer, Ø-Puls, Maximalpuls, Zeit im Zielbereich und HRV (RMSSD) aus den gespeicherten Reihen berechnen. Werte ohne Signal (0) MUST bei Ø, Max und Zone unberücksichtigt bleiben. RMSSD MUST Artefakte nach der festgelegten Regel verwerfen und bei weniger als 30 gültigen Differenzen fehlen.

#### Scenario: Zeit in Zone
- **GIVEN** Intervall 5 s, Zielbereich 120–140, Pulsreihe 118, 125, 0, 141, 130
- **WHEN** die Kennzahlen berechnet werden
- **THEN** ist Ø 128,5 bpm, Max 141 bpm und Zeit im Zielbereich 10 s

#### Scenario: RMSSD mit Artefakt
- **GIVEN** RR-Werte mit einem Einzelwert von 2 400 ms zwischen Werten um 800 ms
- **WHEN** RMSSD berechnet wird
- **THEN** fließen weder der 2 400-ms-Wert noch seine Differenzen ein

### Requirement: Tagebuch und Detail

Cardio-Einheiten SHALL im Trainings-Tagebuch und im Kalender im passenden Monat erscheinen, erkennbar an Label und Symbol ihrer Sportart und mit Dauer, Ø-Puls und Anteil im Zielbereich. Die Detailansicht MUST Label und Symbol der Sportart, die Pulskurve mit Zielband, die Kennzahlen und die änderbaren Werte (Distanz ohne Strecke, kcal, Notiz, bei Arten mit Leistung Ø-Leistung) zeigen. Bei Arten ohne Leistung DARF die App keine Ø-Leistung anbieten. Löschen MUST bestätigt werden.

#### Scenario: Eintrag im Tagebuch
- **GIVEN** eine beendete Einheit vom 18.10. mit 30 min, Ø 132 bpm und 78 % im Zielbereich
- **WHEN** der Nutzer das Tagebuch öffnet
- **THEN** steht im Oktober „Rad-Ergometer · 30 min“ mit „Ø 132 bpm · 78 % in Zone“

#### Scenario: Werte nachtragen
- **GIVEN** eine gespeicherte Einheit
- **WHEN** der Nutzer 14,2 km und 165 W einträgt
- **THEN** zeigt die Detailansicht „Distanz 14,2 km“ und „Ø-Leistung 165 W“ und die Änderung wird synchronisiert

#### Scenario: Laufen ohne Leistung
- **GIVEN** eine gespeicherte Laufeinheit
- **WHEN** der Nutzer die Werte bearbeitet
- **THEN** bietet die App Distanz und kcal an, aber kein Feld „Ø-Leistung“

#### Scenario: Laufen mit Strecke
- **GIVEN** eine mit GPS aufgezeichnete Laufeinheit über 5,03 km
- **WHEN** der Nutzer die Werte bearbeitet
- **THEN** bietet die App kcal und Notiz an, zeigt die Distanz mit „Gemessen per GPS“ und bietet kein Distanzfeld an

### Requirement: Sync und Nutzerisolation

Cardio-Einheiten SHALL über den bestehenden Sync-Vertrag als Ressource `CardioSession` gespeichert, geändert und gelöscht werden. Das Backend MUST die Einheit an den angemeldeten Nutzer binden, ungültige Werte mit `validation_failed` ablehnen und veraltete Basisversionen mit `stale_base_version` beantworten. Kein Nutzer MUST Einheiten eines anderen Nutzers lesen, ändern oder löschen können.

#### Scenario: Wiederholtes Senden
- **GIVEN** eine gesendete `saveCardioSession`-Mutation, deren Antwort verloren ging
- **WHEN** die App dieselbe Mutation erneut sendet
- **THEN** antwortet der Server mit dem gespeicherten Ergebnis und legt keine zweite Einheit an

#### Scenario: Fremde Einheit
- **GIVEN** Nutzer A besitzt die Einheit X
- **WHEN** Nutzer B `deleteCardioSession` für X sendet
- **THEN** antwortet der Server mit `resource_not_found` und X bleibt erhalten

#### Scenario: Ungültige Pulsreihe
- **GIVEN** eine Pulsreihe mit dem Wert 400
- **WHEN** die App sie sendet
- **THEN** lehnt der Server mit `validation_failed` ab und die Einheit bleibt lokal erhalten und ist als Konflikt sichtbar

#### Scenario: Offline beendet
- **GIVEN** das iPhone ist offline
- **WHEN** der Nutzer eine Einheit beendet
- **THEN** ist sie sofort im Tagebuch sichtbar und wird beim nächsten Sync gesendet

### Requirement: Live Activity während Cardio

Während einer laufenden Cardio-Einheit SHALL die App eine Live Activity mit Label der Sportart, Puls, Zonenstatus, Zielbereich und Dauer zeigen, sofern Live Activities erlaubt sind. Sie MUST bei gesperrtem Display aktualisiert werden und mit dem Beenden der Einheit enden.

#### Scenario: Gesperrtes Display
- **GIVEN** eine laufende Einheit mit Zielbereich 125–140 und gesperrtem iPhone
- **WHEN** der Puls von 130 auf 145 steigt
- **THEN** zeigt die Live Activity 145 bpm und „Zu hoch“ mit ↑ in Rot

#### Scenario: Sportart in der Live Activity
- **GIVEN** eine laufende Einheit auf dem Rudergerät
- **WHEN** die Live Activity erscheint
- **THEN** steht dort „Rudergerät“

#### Scenario: Live Activities aus
- **GIVEN** Live Activities sind in den iOS-Einstellungen aus
- **WHEN** der Nutzer eine Einheit startet
- **THEN** läuft die Einheit mit Alarm normal, ohne Live Activity und ohne Fehlermeldung

#### Scenario: Beenden
- **GIVEN** eine laufende Einheit mit Live Activity
- **WHEN** der Nutzer „Beenden“ tippt
- **THEN** verschwindet die Live Activity

### Requirement: Export nach Apple Health

Der Nutzer SHALL eine beendete Cardio-Einheit nach Apple Health sichern können, von Hand oder automatisch: als Workout ihrer Sportart (Rad-Ergometer als Radfahren, Ski-Ergometer als Skilanglauf, Stepper als Treppensteigen) mit Pulsproben und, falls vorhanden, Distanz und kcal. Indoor-Arten MUST als Indoor-Workout markiert sein. Ein erneuter Export derselben Inhalte MUST ohne Dublette mit „bereits vorhanden“ enden. Ohne Schreibrecht MUST die App den Grund zeigen.

#### Scenario: Erster Export
- **GIVEN** eine beendete Rad-Ergometer-Einheit mit 360 Pulswerten
- **WHEN** der Nutzer „In Apple Health sichern“ tippt und erlaubt
- **THEN** enthält Apple Health ein Indoor-Radtraining mit Pulsproben und die Detailansicht zeigt „In Apple Health gesichert“

#### Scenario: Laufeinheit exportieren
- **GIVEN** eine beendete Laufeinheit mit 5,2 km
- **WHEN** der Nutzer sie nach Apple Health sichert
- **THEN** enthält Apple Health ein Lauftraining ohne Indoor-Markierung mit 5,2 km und Pulsproben

#### Scenario: Doppelt tippen
- **GIVEN** eine bereits exportierte Einheit
- **WHEN** der Export erneut läuft
- **THEN** entsteht kein zweites Workout

### Requirement: Zonen-Empfehlung

Hat der Nutzer unter „Persönliche Daten“ eine maximale Herzfrequenz oder ein Geburtsdatum angegeben, SHALL die App die Zonen 1–5 nach der festgelegten Formel berechnen, mit Ruhepuls aus dem Profil nach Karvonen, und als Auswahl beim Festlegen des Zielbereichs anbieten. Ohne diese Angaben MUST die Auswahl fehlen und ein Hinweis auf „Persönliche Daten“ erscheinen. Die Cardio-Einstellungen MUST keine Eingabe für Alter, Maximalpuls oder Ruhepuls haben.

#### Scenario: Zone 2 aus Maximalpuls
- **GIVEN** Maximalpuls 190, kein Ruhepuls
- **WHEN** der Nutzer im Start-Sheet „Zone 2“ tippt
- **THEN** ist der Zielbereich 114–133 bpm

#### Scenario: Karvonen
- **GIVEN** Maximalpuls 190 und Ruhepuls 60
- **WHEN** die Zonen berechnet werden
- **THEN** ist Zone 2 = 138–151 bpm

#### Scenario: Alter statt Maximalpuls
- **GIVEN** Alter 30 laut Geburtsdatum in „Persönliche Daten“, kein Maximalpuls
- **WHEN** die Zonen berechnet werden
- **THEN** gilt HFmax 187 und Zone 2 = 112–131 bpm

#### Scenario: Zonen aus der Profil-Max-HF
- **GIVEN** unter „Persönliche Daten“ steht die maximale Herzfrequenz 180
- **WHEN** der Nutzer die Cardio-Einstellungen öffnet
- **THEN** zeigt die Zeile „Herzdaten“ „180 bpm max.“, und die Zonen sind 90–108, 108–126, 126–144, 144–162 und 162–180 bpm

### Requirement: Wochenstatistik Cardio

Das Statistik-Segment SHALL je Woche (Montag–Sonntag, lokal) die Minuten im Zielbereich, die Zahl der Einheiten und die Gesamtdauer der letzten 8 Wochen zeigen, zusammen mit einem einstellbaren Wochenziel (Standard 150 min).

#### Scenario: Laufende Woche
- **GIVEN** in dieser Woche drei Einheiten mit 30, 35 und 30 min im Zielbereich und einer Gesamtdauer von 1:42 h
- **WHEN** der Nutzer die Statistik öffnet
- **THEN** steht dort „Diese Woche 95 / 150 min · 3 Einheiten · 1:42 h“

#### Scenario: Keine Cardio-Einheiten
- **GIVEN** keine Cardio-Einheit in den letzten 8 Wochen
- **WHEN** der Nutzer die Statistik öffnet
- **THEN** zeigt der Cardio-Bereich einen Hinweis zum Starten statt leerer Balken

### Requirement: Aerobe Form

Die Cardio-Statistik SHALL ab zwei Sportarten einen Filter zeigen (Standard: zuletzt genutzte, sonst die der neuesten Einheit); er MUST für Wochen, Aerobe Form und Erholung gelten. Bei Sportarten mit Leistung SHALL sie für Einheiten mit Ø-Leistung und Ø-Puls den Effizienzfaktor (Leistung ÷ Puls) als Verlauf zeigen und für die häufigste Leistungsstufe ab 3 Einheiten den ersten und letzten Ø-Puls vergleichen; sonst MUST die Karte „Aerobe Form“ fehlen.

#### Scenario: Gleiche Leistung, niedrigerer Puls
- **GIVEN** vier Einheiten mit 148, 152, 150 und 151 W und Ø-Puls 138, 136, 133, 131
- **WHEN** die Statistik berechnet wird
- **THEN** steht dort „bei 150 W: 138 → 131 bpm“

#### Scenario: Ohne Leistung
- **GIVEN** keine Einheit mit Ø-Leistung
- **WHEN** der Nutzer die Statistik öffnet
- **THEN** erscheint der Hinweis, die Ø-Leistung einzutragen, und kein Diagramm

#### Scenario: Filter auf Laufen
- **GIVEN** Rad-Ergometer- und Laufeinheiten, zuletzt wurde „Laufen“ genutzt
- **WHEN** der Nutzer die Statistik öffnet
- **THEN** ist „Laufen“ gewählt, die Wochen zählen nur Laufeinheiten und „Aerobe Form“ fehlt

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

### Requirement: HRV-Messung in Ruhe

Der Nutzer SHALL mit verbundenem Gurt eine geführte Ruhemessung (Standard 2 min nach 30 s Einschwingen) durchführen können. Ruhepuls (Median) und RMSSD MUST im Check-in des Tages gespeichert werden. Bei mehr als 20 % verworfenen RR-Werten MUST die App vor dem Speichern nachfragen.

#### Scenario: Messung speichern
- **GIVEN** ein verbundener Gurt
- **WHEN** der Nutzer eine 2-Minuten-Messung abschließt
- **THEN** enthält der heutige Check-in Ruhepuls und HRV, und der Verlauf zeigt den neuen Punkt

#### Scenario: Ohne Gurt
- **GIVEN** kein verbundener Gurt
- **WHEN** der Nutzer „HRV-Messung“ öffnet
- **THEN** ist „Messung starten“ deaktiviert und die App erklärt, dass ein Gurt nötig ist

#### Scenario: Unruhige Messung
- **GIVEN** 25 % der RR-Werte wurden verworfen
- **WHEN** die Messung endet
- **THEN** fragt die App „Messung unruhig – wiederholen?“

#### Scenario: Ruhepuls für Zonen
- **GIVEN** sieben Messungen mit Ruhepuls-Median 58
- **WHEN** der Nutzer „Als Ruhepuls übernehmen“ tippt
- **THEN** rechnen die Zonen mit Ruhepuls 58 (Karvonen)

### Requirement: Rückwärtskompatibler Vertrag

Die neuen Felder SHALL optional sein. Das Backend MUST Werte außerhalb der Grenzen mit `validation_failed` ablehnen und Einheiten bzw. Check-ins ohne die Felder unverändert akzeptieren.

#### Scenario: Alte App
- **GIVEN** eine App-Version ohne Erholungsfelder
- **WHEN** sie eine Cardio-Einheit speichert
- **THEN** speichert der Server sie mit leeren Erholungswerten

### Requirement: Cardio nach dem Krafttraining anbieten

Nach dem Beenden eines aktiven Krafttrainings SHALL die Zusammenfassung „Cardio anhängen“ anbieten, sofern die Einstellung an ist und keine Cardio-Einheit läuft. Hat das Training einen offenen Block „danach“, MUST die Karte den ersten zeigen und „Starten“ sein vorausgefülltes Start-Sheet öffnen. Sonst MUST „Starten“ mit dem gemerkten Gurt, der zuletzt genutzten Sportart und der zuletzt genutzten Vorlage bzw. dem letzten Zielbereich starten.

#### Scenario: Push beendet
- **GIVEN** das Krafttraining „Push“ läuft, zuletzt wurde „Zone 2 – 30 min“ auf dem Rudergerät genutzt
- **WHEN** der Nutzer „Push“ beendet und in der Zusammenfassung „Starten“ tippt
- **THEN** läuft eine Einheit auf dem Rudergerät mit „Zone 2 – 30 min“ und die Live-Ansicht ist offen

#### Scenario: Ausgeschaltet
- **GIVEN** „Cardio nach Krafttraining anbieten“ ist aus
- **WHEN** der Nutzer ein Krafttraining beendet
- **THEN** zeigt die Zusammenfassung keine Cardio-Karte

#### Scenario: Offener Block danach
- **GIVEN** das Krafttraining „Push“ mit offenem Block „Crosstrainer · 10 min“ danach
- **WHEN** der Nutzer „Push“ beendet und in der Zusammenfassung „Starten“ tippt
- **THEN** öffnet sich das Start-Sheet mit Crosstrainer und 10 min, und die Einheit erledigt danach diesen Block

### Requirement: Intervall-Vorlagen

Der Nutzer SHALL Vorlagen aus Phasen mit Dauer und Zielbereich (Zone oder bpm) wählen, anlegen, ändern und löschen können. Eigene Vorlagen MUST auf allen Geräten des Kontos und über MCP gleich sein; mitgelieferte bleiben fest in der App. Während einer Einheit mit Vorlage MUST der Zielbereich zu Phasenbeginn wechseln, und der Wechsel MUST angekündigt werden, auch bei gesperrtem Display.

#### Scenario: 4×4
- **GIVEN** Maximalpuls 190 und die Vorlage „4×4 (Norwegisch)“
- **WHEN** nach 10 min Aufwärmen die erste Belastungsphase beginnt
- **THEN** gilt Ziel 152–171 bpm und es erscheint „Phase 2/9 · Belastung 4:00 – Ziel 152–171“

#### Scenario: Karenz pro Phase
- **GIVEN** eine Belastungsphase beginnt mit Puls 140 bei Ziel 152–171
- **WHEN** der Puls innerhalb von 15 s auf 155 steigt
- **THEN** erscheint kein Alarm „Puls zu niedrig“

#### Scenario: Zonenvorlage ohne Zonen
- **GIVEN** keine Maximalpuls- oder Altersangabe
- **WHEN** der Nutzer „4×4 (Norwegisch)“ wählt
- **THEN** ist „Starten“ deaktiviert mit Verweis auf die Cardio-Einstellungen

#### Scenario: Vorlage zu Ende
- **GIVEN** die letzte Phase ist abgelaufen
- **WHEN** der Nutzer weiterfährt
- **THEN** läuft die Einheit weiter ohne Zielbereich, bis er beendet

#### Scenario: Vorlage auf zweitem Gerät
- **GIVEN** der Nutzer legt auf Gerät A die Vorlage „Schwelle 3×10“ an und ändert danach die Dauer der zweiten Phase
- **WHEN** Gerät B synchronisiert
- **THEN** zeigt Gerät B „Schwelle 3×10“ mit der geänderten Phase in „Eigene“ und im Start-Sheet
- **AND** nach dem Löschen auf Gerät A und dem nächsten Sync fehlt sie auf Gerät B

#### Scenario: Vom Assistenten angelegt
- **GIVEN** der Assistent hat über MCP die Vorlage „4×4 Rad“ angelegt
- **WHEN** das Telefon synchronisiert
- **THEN** steht „4×4 Rad“ unten in „Eigene“ und ist im Start-Sheet wählbar

### Requirement: Phasen in der gespeicherten Einheit

Eine Einheit mit Vorlage SHALL Vorlagenname und aufgelöste Phasen speichern. Die Zeit im Zielbereich MUST gegen die jeweils gültige Phase gerechnet werden. Die Pulskurve MUST das Zielband stufenweise je Phase zeigen.

#### Scenario: Zeit im Ziel je Phase
- **GIVEN** Phase 1 (0–5 s, Ziel 110–130) und Phase 2 (5–10 s, Ziel 150–170), Intervall 5 s, Werte 120 und 160
- **WHEN** die Kennzahlen berechnet werden
- **THEN** ist die Zeit im Zielbereich 10 s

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

### Requirement: Rückmeldung bei Aufzeichnung und Messung

Start und Ende einer Cardio-Aufzeichnung SHALL spürbar sein: Starten gibt eine leichte Haptik, Beenden mit Speichern Erfolgs-Haptik und eine VoiceOver-Ansage, Verwerfen und Löschen einer Einheit Lösch-Haptik mit kurzer Bestätigung. Eine laufende HRV-Messung oder ein noch nicht gesichertes Ergebnis MUST NOT durch Abbrechen, Zurückwischen oder Wiederholen ohne Rückfrage verloren gehen. Das Ende einer HRV-Messung SHALL spürbar sein und angesagt werden.

#### Scenario: Zurück während der HRV-Messung
- **GIVEN** eine HRV-Messung läuft
- **WHEN** der Nutzer zurückwischt
- **THEN** fragt die App „Messung abbrechen?“, und nur „Messung abbrechen“ beendet die Messung und schließt den Screen

#### Scenario: Wiederholen mit ungesichertem Ergebnis
- **GIVEN** eine HRV-Messung hat ein speicherbares, noch nicht gespeichertes Ergebnis
- **WHEN** der Nutzer „Wiederholen“ tippt
- **THEN** fragt die App „Ergebnis verwerfen?“, bevor eine neue Messung startet

#### Scenario: Ende der HRV-Messung
- **GIVEN** eine HRV-Messung läuft
- **WHEN** die Messdauer abgelaufen ist
- **THEN** gibt das Gerät Erfolgs-Haptik, bei unruhiger oder unbrauchbarer Messung Warn-Haptik, und VoiceOver sagt das Ergebnis an

### Requirement: Tippflächen im Cardio-Bereich

Eigene Tippflächen im Cardio-Bereich (laufende Karte, Zonen-Chips, Hinweise zu den Cardio-Einstellungen, Vorlagen- und Phasenzeilen) SHALL beim Drücken reagieren, für VoiceOver Buttons sein und mindestens 44 pt groß sein. Langes Drücken auf Vorlagen und Phasen SHALL Haptik geben und als VoiceOver-Aktion „Optionen“ erreichbar sein.

#### Scenario: Zonen-Chip wählen
- **GIVEN** der Zielbereich-Editor zeigt Zonen-Chips
- **WHEN** der Nutzer „Zone 2“ antippt
- **THEN** gibt das Gerät Auswahl-Haptik und VoiceOver liest „Zone 2, 115 bis 130 bpm“ als ausgewählt

#### Scenario: Vorlage duplizieren
- **GIVEN** die Vorlagenliste ist offen
- **WHEN** der Nutzer „4×4 (Norwegisch)“ lange drückt und „Duplizieren“ wählt
- **THEN** zeigt die Bestätigung „„4×4 (Norwegisch) Kopie“ angelegt“ mit Haptik

### Requirement: Fehler und Textalternativen im Cardio-Bereich

Fehler MUST an der auslösenden Aktion erscheinen und angesagt werden. Die Statistik MUST einen Ladefehler mit „Erneut versuchen“ zeigen statt zu verschwinden. Die Pulskurve SHALL eine Textalternative mit Dauer, Spanne, Durchschnitt und Zielbereich haben.

#### Scenario: Ergometer-Wert nicht gespeichert
- **GIVEN** die Detailansicht einer Einheit
- **WHEN** das Speichern der Distanz scheitert
- **THEN** steht der Fehler unter der Sektion „Ergometer“ und VoiceOver sagt ihn an

#### Scenario: Statistik nicht ladbar
- **GIVEN** die Cardio-Einheiten lassen sich nicht lesen
- **WHEN** die Statistik erscheint
- **THEN** zeigt der Bereich „Cardio“ den Fehler und „Erneut versuchen“

#### Scenario: Pulskurve mit VoiceOver
- **GIVEN** eine Einheit über 30 Minuten mit Puls 120 bis 160 bpm
- **WHEN** VoiceOver die Pulskurve vorliest
- **THEN** hört der Nutzer Dauer, Spanne, Durchschnitt und Zielbereich

### Requirement: Sportarten im Zonentrainer

Eine Cardio-Einheit SHALL genau eine Sportart aus der Anforderung „Liste der Sportarten“ haben. Gespeicherte Rad-Ergometer-Einheiten MUST unverändert bleiben.

#### Scenario: Unbekannte Sportart
- **GIVEN** eine Einheit mit Sportart `Swimming`
- **WHEN** die App sie sendet
- **THEN** lehnt der Server mit `validation_failed` ab

#### Scenario: Bestehende Einheiten nach der Migration
- **GIVEN** eine gespeicherte Rad-Ergometer-Einheit mit 165 W
- **WHEN** die Migration `AddCardioActivityTypes` läuft
- **THEN** bleibt die Einheit mit Sportart `IndoorCycling`, 165 W und Version unverändert

### Requirement: Leistung je Sportart

Distanz und Energie MUST für alle Sportarten optional sein. Eine Ø-Leistung MUST der Server bei Sportarten ohne Leistung mit `validation_failed` ablehnen und bei Sportarten mit Leistung annehmen.

#### Scenario: Laufen mit Leistung
- **GIVEN** eine Einheit mit Sportart `Running` und Ø-Leistung 200 W
- **WHEN** die App sie sendet
- **THEN** lehnt der Server mit `validation_failed` ab

#### Scenario: Rudern mit Leistung
- **GIVEN** eine Einheit mit Sportart `Rowing` und Ø-Leistung 180 W
- **WHEN** die App sie sendet
- **THEN** speichert der Server sie mit 180 W

### Requirement: Workouts aus Apple Health übernehmen

Nach der Freigabe MUST die App bei Start und Rückkehr neue Workouts aus Apple Health als Cardio-Einheiten mit `source` `healthKit` und Quellname anlegen: Laufen, Gehen, Wandern, Indoor-Rad, Rad draußen, Rudern, Crosstrainer, Stepper, Indoor-Skilanglauf (`SkiErgometer`), mit Distanz, aktiver Energie und Puls, ohne Strecke. Andere Sportarten MUST übersprungen werden. Importierte Einheiten MUST NOT nach Apple Health exportiert werden und zählen im Aktivitätsvorschlag wie aufgezeichnete.

#### Scenario: Krafttraining der Uhr
- **GIVEN** ein Krafttraining-Workout der Uhr in Apple Health
- **WHEN** die App importiert
- **THEN** entsteht keine Cardio-Einheit

#### Scenario: Wanderung und Radtour
- **GIVEN** in Apple Health ein Wander-Workout und ein Rad-Workout ohne Indoor-Kennzeichen, beide mit Route
- **WHEN** die App importiert
- **THEN** entstehen eine Einheit `Hiking` und eine Einheit `OutdoorCycling` mit Distanz, Energie und Puls und ohne Strecke

#### Scenario: Indoor-Rad bleibt Rad-Ergometer
- **GIVEN** ein Rad-Workout mit Indoor-Kennzeichen in Apple Health
- **WHEN** die App importiert
- **THEN** entsteht eine Einheit `IndoorCycling`

### Requirement: Doppelte Workouts überspringen

Die importierte Einheit MUST die UUID des Workouts als ID haben. Übersprungen werden Workouts, die Gainer selbst exportiert hat, bekannte oder gelöschte IDs und Workouts, die sich mit einer vorhandenen Einheit zu mindestens 50 % der kürzeren Dauer überschneiden. Von sich überschneidenden neuen Workouts MUST eines bleiben, bevorzugt nicht von Strava.

#### Scenario: Uhr und Strava liefern dasselbe Workout
- **GIVEN** ein Crosstrainer-Workout der Apple Watch und dieselbe Aktivität von Strava in Apple Health
- **WHEN** die App geöffnet wird
- **THEN** entsteht genau eine Einheit `Elliptical` mit der Quelle der Uhr
- **AND** ein weiterer Lauf legt nichts mehr an

#### Scenario: Gelöschte Einheit
- **GIVEN** der Nutzer hat eine importierte Einheit gelöscht
- **WHEN** die App erneut importiert
- **THEN** kommt die Einheit nicht zurück

### Requirement: Aufwärmzeit wählen

Die Aufwärmzeit ohne Alarm (0, 1, 2, 3 oder 5 min) SHALL in „Cardio starten“ und in den Cardio-Einstellungen mit Werkzeugtasten Minus und Plus (44 × 44, Radius 12) gewählt werden. 0 heißt „Ohne“. Am Ende der Stufen MUST die jeweilige Taste gesperrt sein.

#### Scenario: Längste Stufe
- **GIVEN** in „Cardio starten“ steht die Aufwärmzeit auf 3 min
- **WHEN** der Nutzer „+“ tippt
- **THEN** steht „5 min“ und „+“ ist gesperrt
- **AND** „Starten“ übernimmt 300 s Aufwärmzeit

#### Scenario: Ohne Aufwärmen
- **GIVEN** die Aufwärmzeit steht auf 1 min
- **WHEN** der Nutzer „−“ tippt
- **THEN** steht „Ohne“ und „−“ ist gesperrt

### Requirement: Zonenstatus ohne Farbe allein

Der Zonenstatus in der Live-Ansicht und in der Live Activity MUST ohne Farbe erkennbar sein: „Im Zielbereich“ mit Haken in Textfarbe, „Zu hoch“ mit ↑ in Rot, „Zu niedrig“ mit ↓ in Stahlblau, jeweils mit dem Wort. Ohne Puls steht nur „Kein Signal“ bzw. „Kein Gurt“ in Sekundärtext. VoiceOver SHALL Puls und Wort lesen, nicht das Symbol. Unter dem Puls SHALL ein Zonenbalken Zielband und Puls als Zeiger zeigen; VoiceOver liest ihn nicht.

#### Scenario: Zu hoch
- **GIVEN** eine laufende Einheit mit Zielbereich 125–140
- **WHEN** der Puls auf 150 steigt
- **THEN** steht unter der Pulszahl „Zu hoch“ mit ↑ in Rot
- **AND** VoiceOver liest „150 bpm, Zu hoch“

#### Scenario: Im Zielbereich
- **GIVEN** eine laufende Einheit mit Zielbereich 125–140
- **WHEN** der Puls bei 130 liegt
- **THEN** steht „Im Zielbereich“ mit Haken in Textfarbe, ohne Grün

#### Scenario: Ohne Farbe unterscheidbar
- **GIVEN** „Farbfilter: Graustufen“ ist in den iOS-Bedienungshilfen an
- **WHEN** der Puls aus dem Zielbereich nach oben bzw. unten wandert
- **THEN** unterscheiden ↑ und ↓ sowie die Wörter „Zu hoch“ und „Zu niedrig“ die beiden Zustände

#### Scenario: Live Activity
- **GIVEN** eine laufende Einheit mit Live Activity und Zielbereich 125–140
- **WHEN** der Puls auf 115 fällt
- **THEN** zeigt die Live Activity „Zu niedrig“ mit ↓ in Stahlblau

#### Scenario: Zonenbalken unter dem Puls
- **GIVEN** eine laufende Einheit mit Zielbereich 120–140
- **WHEN** der Puls bei 152 liegt
- **THEN** zeigt unter der Pulszahl ein Balken von 100 bis 160 bpm das Zielband mit „120“ und „140“ an den Kanten und einen Zeiger rechts vom Band
- **AND** liest VoiceOver weiter „152 bpm, Zu hoch“ ohne den Balken

#### Scenario: Puls weit außerhalb oder ohne Puls
- **GIVEN** eine laufende Einheit mit Zielbereich 120–140
- **WHEN** der Puls auf 175 steigt bzw. der Gurt kein Signal liefert
- **THEN** steht der Zeiger am rechten Rand mit Pfeil nach außen bzw. zeigt der Balken nur das Zielband ohne Zeiger

#### Scenario: Statusfarben der gewählten Farbwelt
- **GIVEN** die Farbwelt Mitternacht und der Dunkelmodus sind aktiv
- **WHEN** der Puls im Zielbereich liegt
- **THEN** steht „Im Zielbereich“ in der Textfarbe von Mitternacht, und die laufende Dauer steht als Live-Wert in Mint

### Requirement: Lebendiges Puls-Panel

Das Puls-Panel der Live-Ansicht SHALL ihre Jetzt-Karte sein: Kicker „PULS“ über der Pulszahl, das Zielband im Zonenbalken in Signalfarbe (hell und mit „Kontrast erhöhen“ mit Tintenkontur) und in Mitternacht dunkel der eine Glow des Screens. Liegt der Puls außerhalb des Zielbereichs, MUST die Pulszahl und die Panelkante in Warnfarbe stehen; Symbol und Wort des Zonenstatus bleiben wie bisher, damit der Zustand ohne Farbe erkennbar ist. Das Panel hat keine Signaltaste.

#### Scenario: Puls über dem Zielbereich
- **GIVEN** eine laufende Einheit mit Zielbereich 125–140
- **WHEN** der Puls auf 150 steigt
- **THEN** stehen „150“ und die Kante des Puls-Panels in Warnfarbe, und darunter steht weiter „Zu hoch“ mit ↑ in Rot

#### Scenario: Puls im Zielbereich
- **GIVEN** eine laufende Einheit mit Zielbereich 125–140
- **WHEN** der Puls bei 130 liegt
- **THEN** steht die Pulszahl in Textfarbe, das Panel trägt seine ruhige Kante, und das Zielband ist in Signalfarbe gefüllt

#### Scenario: Glow in Mitternacht
- **GIVEN** die Farbwelt Mitternacht im Dunkelmodus und eine laufende Einheit
- **WHEN** die Live-Ansicht erscheint
- **THEN** trägt nur das Puls-Panel einen Glow, mit „Kontrast erhöhen“ keiner

### Requirement: Cardio automatisch in Apple Health sichern

Mit „Trainings automatisch sichern“ (standardmäßig an) MUST die App eigene beendete Cardio-Einheiten nach dem Speichern ohne Nutzeraktion exportieren, geänderte Export-Inhalte mit höherer Version ersetzen, ohne Puls, Distanz oder Energie doppelt zu hinterlassen, und gelöschte exportierte Einheiten in Apple Health löschen. Importierte (`healthKit`) und nachgetragene (`manual`) Einheiten MUST NOT automatisch exportiert werden. Fehler DÜRFEN Beenden und Speichern nicht abbrechen.

#### Scenario: Einheit nach dem Speichern sichern
- **GIVEN** der Schalter ist an und Gainer darf Workouts schreiben
- **WHEN** der Nutzer eine Cardio-Einheit beendet
- **THEN** exportiert die App sie ohne weiteren Tipp und die Detailansicht zeigt „In Apple Health gesichert“

#### Scenario: Geänderte Einheit ersetzen
- **GIVEN** eine exportierte Einheit
- **WHEN** der Nutzer ihre Distanz ändert
- **THEN** exportiert die App sie mit höherer Version neu, HealthKit ersetzt das Workout und die Proben der alten Version werden entfernt
- **AND** eine Änderung nur der Notiz schreibt nichts nach Apple Health

#### Scenario: Erneuter Export einer geänderten Einheit scheitert
- **GIVEN** eine exportierte Einheit, deren Distanz der Nutzer geändert hat
- **WHEN** der erneute Export nach Apple Health scheitert
- **THEN** zeigt die Detailansicht die Einheit nicht als gesichert, sondern den fehlgeschlagenen Export mit Wiederholungsmöglichkeit
- **AND** die App behält Sync-Identifier und Version des früheren Exports, damit ein späterer Export ihn ersetzt und eine Löschung ihn findet

#### Scenario: Entfernen ersetzter Proben scheitert
- **GIVEN** eine geänderte Einheit, deren neues Workout Apple Health schon hält
- **WHEN** das Abfragen oder Löschen der Puls-, Distanz- oder Energieproben der alten Version scheitert
- **THEN** meldet der Export einen Fehler statt „gesichert“, die Detailansicht zeigt den fehlgeschlagenen Export und der nächste automatische Lauf versucht es erneut, auch bei unveränderten Inhalten
- **AND** jeder Exportaufruf, auch bei schon vorhandener Version, löscht nur Gainers eigene Proben dieser Einheit mit anderer Version, erkannt an Gainers eigenem Metadaten-Schlüssel, bis keine ersetzte Probe mehr übrig ist
- **AND** scheitert schon das Abfragen der alten Proben, bricht der Export ab, bevor er etwas schreibt

#### Scenario: Gelöschte Einheit entfernen
- **GIVEN** eine exportierte Einheit
- **WHEN** der Nutzer sie in Gainer löscht
- **THEN** löscht die App Gainers Workout mit dessen Sync-Identifier samt zugeordneten Proben aus Apple Health

#### Scenario: Einheit nach gescheitertem Export löschen
- **GIVEN** ein Export einer Einheit scheiterte, nachdem Apple Health Workout oder Proben schon gespeichert haben kann
- **WHEN** der Nutzer die Einheit in Gainer löscht
- **THEN** löscht die App über die im Ledger vermerkte Kennung Gainers Workout und alle Gainer-Proben dieser Einheit, auch solche ohne Workout
- **AND** scheitert das, bleibt die Löschung wiederholbar

#### Scenario: Zurückgenommene Änderung nach gescheitertem Export
- **GIVEN** eine exportierte Einheit, deren geänderte Fassung Apple Health beim gescheiterten Export schon mit höherer Version erhalten haben kann
- **WHEN** der Nutzer die Änderung zurücknimmt
- **THEN** exportiert die App die Einheit mit einer Version über der versuchten, damit Apple Health die zurückgenommenen Inhalte erhält statt „schon vorhanden“ zu melden

#### Scenario: Importierte Einheit
- **GIVEN** eine aus Apple Health importierte Einheit (Quelle `healthKit`)
- **WHEN** ein automatischer Lauf stattfindet
- **THEN** exportiert die App sie nicht

#### Scenario: Exportfehler beim Beenden
- **GIVEN** Apple Health meldet beim automatischen Export einen Fehler
- **WHEN** der Nutzer eine Cardio-Einheit beendet
- **THEN** ist die Einheit gespeichert und die Detailansicht zeigt den fehlgeschlagenen Export mit Wiederholungsmöglichkeit

#### Scenario: Nachgetragene Einheit
- **GIVEN** eine über den Assistenten nachgetragene Einheit (Quelle `manual`) und der Schalter ist an
- **WHEN** ein automatischer Lauf stattfindet
- **THEN** exportiert die App sie nicht, und die Detailansicht bietet weiter „In Apple Health sichern“ an

### Requirement: Apple Watch als Pulsquelle

Ist eine Apple Watch gekoppelt und die Gainer-Watch-App installiert, SHALL die Sensorwahl neben Gurten die Quelle „Apple Watch“ anbieten. Sonst MUST die Zeile fehlen und eine kurze Erklärung die Voraussetzung nennen. Die gewählte Quelle MUST wie ein Gurt gemerkt werden. Pulswerte der Uhr MUST in dieselbe Verarbeitung wie Gurtwerte laufen (Sequenz, Zeit, bpm, Zonenalarm, Live Activity), ohne RR-Intervalle. Ohne Uhr MUST der Gurt-Pfad unverändert bleiben.

#### Scenario: Uhr wählen
- **GIVEN** eine gekoppelte Apple Watch mit installierter Gainer-App
- **WHEN** der Nutzer im Start-Sheet „Apple Watch“ wählt und die Einheit startet
- **THEN** erscheinen die Pulswerte der Uhr in der Live-Ansicht wie Gurtwerte, und beim nächsten Start ist „Apple Watch“ vorausgewählt

#### Scenario: Keine Uhr
- **GIVEN** keine gekoppelte Apple Watch
- **WHEN** der Nutzer die Sensorwahl öffnet
- **THEN** fehlt die Zeile „Apple Watch“, eine kurze Erklärung nennt die Voraussetzung, und „Gurt suchen“ funktioniert wie bisher

### Requirement: Watch-App während Cardio

Startet auf dem iPhone eine Cardio-Einheit mit der Uhr als Quelle, MUST die Gainer-Watch-App automatisch starten und eine Workout-Sitzung mit Live-Puls führen. Ihre Hauptseite SHALL groß die aktive Dauer, ein Zonenband 1–5 mit der Zone als Wort und dem Puls sowie unten Energie und Distanz zeigen; ihre Sitzung misst diese Werte für das iPhone. Auf der Uhr allein MUST sich nur eine Outdoor-Einheit starten lassen. Während der Erholungsmessung MUST die Uhr weiter Puls liefern.

#### Scenario: Start auf dem iPhone
- **GIVEN** die Uhr ist als Quelle gemerkt
- **WHEN** der Nutzer auf dem iPhone eine Einheit „Laufen“ startet
- **THEN** startet die Watch-App, zeigt groß die Dauer, das Zonenband mit der Zone als Wort und den Puls, und das iPhone erhält ihre Pulswerte sowie Energie und Distanz

#### Scenario: Zone ohne Farbe erkennbar
- **GIVEN** eine laufende Einheit mit Zonen 1–5 und Puls 142 in Zone 3
- **WHEN** die Uhr die Hauptseite zeigt
- **THEN** ist das dritte Segment höher und umrandet, daneben steht „Zone 3“ und „142“, der Hintergrund bleibt schwarz, und VoiceOver liest „Zone 3, Puls 142“

#### Scenario: Kein Pulssignal
- **GIVEN** eine laufende Einheit, und die Uhr misst keinen Puls
- **WHEN** die Uhr die Hauptseite zeigt
- **THEN** bleibt das Zonenband ohne Markierung, und daneben steht „Kein Signal“

#### Scenario: Energie und Distanz auf der Uhr
- **GIVEN** eine laufende Einheit „Laufen“ mit gezählten 212 kcal und 3 420 m der Uhr
- **WHEN** die Uhr die Hauptseite zeigt
- **THEN** stehen unten „3,42 km“ und „212 kcal“; ohne Uhrwerte steht dort nur der Puls, nie eine Schätzung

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

### Requirement: Uhr ohne iPhone beenden

Ist das iPhone nicht erreichbar, SHALL die Uhr statt der Kopfzeile „iPhone nicht erreichbar“ und den letzten bekannten Stand mit deaktivierten Aktionen zeigen. Läuft ihre Workout-Sitzung, SHALL ihre Steuerseite „Auf der Uhr beenden“ anbieten, auch in Erholung und Ruhemessung. Es MUST nur die Sitzung der Uhr beenden und ihr Workout verwerfen; Einheit, Training oder Messung auf dem iPhone MUST unverändert bleiben. Ist das iPhone erreichbar, MUST die Uhr diese Aktion nicht zeigen.

#### Scenario: iPhone nicht erreichbar
- **GIVEN** eine laufende Einheit mit der Uhr als Quelle, und das iPhone ist nicht erreichbar
- **WHEN** der Nutzer auf der Steuerseite der Uhr „Auf der Uhr beenden“ tippt
- **THEN** endet die Workout-Sitzung der Uhr ohne Workout in Apple Health, und die Einheit auf dem iPhone läuft weiter

#### Scenario: iPhone erreichbar
- **GIVEN** eine laufende Einheit mit der Uhr als Quelle, und das iPhone ist erreichbar
- **WHEN** die Uhr die Einheit zeigt
- **THEN** bietet ihre Steuerseite „Pause“ und „Beenden“ an, nicht „Auf der Uhr beenden“

#### Scenario: Statuszeile ohne iPhone
- **GIVEN** ein aktives Training auf der Uhr mit offenem Satz, und das iPhone wird unerreichbar
- **WHEN** die Uhr den Zustand zeigt
- **THEN** steht oben „iPhone nicht erreichbar“, Übung und Satz bleiben sichtbar, und „Satz erledigt“ ist deaktiviert

### Requirement: Kein zweites Workout durch die Uhr

Die Workout-Sitzung der Uhr MUST ihr eigenes Workout verwerfen, damit in Apple Health kein zweites Workout entsteht. Der Workout-Import MUST Workouts mit der Bundle-ID der Gainer-Watch-App (`<App-ID>.watchkitapp`) wie Workouts der Gainer-App selbst überspringen.

#### Scenario: Einheit mit der Uhr beendet
- **GIVEN** eine mit der Uhr aufgezeichnete und beendete Einheit
- **WHEN** der Nutzer Apple Health öffnet
- **THEN** gibt es dort kein Workout der Gainer-Watch-App

#### Scenario: Liegengebliebenes Watch-Workout
- **GIVEN** ein Workout der Gainer-Watch-App in Apple Health
- **WHEN** die App importiert
- **THEN** entsteht keine Cardio-Einheit

### Requirement: Ruhemessung mit der Apple Watch

Mit der Uhr als Quelle SHALL die HRV-Messung in Ruhe möglich sein. Der Ruhepuls MUST der Median der Live-Werte im Messfenster sein. Als HRV MUST die App den jüngsten Wert `heartRateVariabilitySDNN` aus Apple Health der letzten 24 h übernehmen und beim Start der Messung die gemeinsame Health-Anfrage stellen, falls diese noch etwas fragen würde. Gespeichert wird im bestehenden HRV-Feld des Check-ins.

#### Scenario: SDNN vorhanden
- **GIVEN** die Uhr als Quelle und in Apple Health ein SDNN-Wert von 48 ms von heute früh
- **WHEN** der Nutzer eine Messung mit Ruhepuls-Median 56 abschließt und speichert
- **THEN** enthält der Check-in Ruhepuls 56 und HRV 48

#### Scenario: Keine erneute Anfrage beim Start
- **GIVEN** die gemeinsame Health-Anfrage ist schon beantwortet, etwa im Check-in-Formular
- **WHEN** der Nutzer eine Ruhemessung mit der Uhr startet
- **THEN** stellt die App keine Anfrage, und die Messung beginnt sofort

### Requirement: Kennzeichnung der Watch-HRV

Die Oberfläche MUST einen HRV-Wert der Uhr als „HRV (SDNN, Apple Watch)“ kennzeichnen und darauf hinweisen, dass er mit RMSSD vom Gurt nicht direkt vergleichbar ist. Ohne SDNN-Wert MUST nur der Ruhepuls gespeichert werden; eine HRV des Check-ins bleibt dann unverändert.

#### Scenario: Ergebnis mit SDNN
- **GIVEN** eine Ruhemessung mit der Uhr und einem SDNN-Wert von 48 ms
- **WHEN** das Ergebnis erscheint
- **THEN** steht dort „HRV (SDNN, Apple Watch)“ 48 ms mit dem Hinweis zur Vergleichbarkeit

#### Scenario: Kein SDNN
- **GIVEN** die Uhr als Quelle und kein SDNN-Wert der letzten 24 h
- **WHEN** der Nutzer eine Messung mit Ruhepuls-Median 58 speichert
- **THEN** enthält der Check-in Ruhepuls 58, und eine vorhandene HRV des Tages bleibt unverändert

### Requirement: Pulswerte der Uhr bei ausgeschaltetem Display

Läuft auf dem iPhone eine Einheit mit der Apple Watch als Pulsquelle, SHALL die Watch-App ihre Workout-Sitzung auf das iPhone spiegeln und Pulswerte und Befehle darüber senden, ohne Spiegelung über WatchConnectivity. Das iPhone MUST gespiegelte Sitzungen ab dem App-Start annehmen, auch nach einem Reconnect, und ihre Daten wie WatchConnectivity-Nachrichten prüfen. Die Uhr MUST ihr Workout weiterhin verwerfen.

#### Scenario: Display der Uhr aus

- **GIVEN** eine laufende Ruhemessung mit der Apple Watch als Quelle und Gainer auf dem iPhone im Vordergrund
- **WHEN** das Display der Uhr ausgeht und die Uhr weiter misst
- **THEN** kommen die Pulswerte über die gespiegelte Sitzung weiter auf dem iPhone an, und die Ansicht zeigt kein „Kein Signal“

### Requirement: Verspätete Pulswerte der Uhr

Das iPhone SHALL Uhr-Werte bis 60 s nach ihrer Messzeit annehmen. Werte in der Zukunft oder nicht jünger als der letzte angenommene MUST es verwerfen. Die Uhr MUST als verbunden gelten, solange der letzte Empfang höchstens 15 s zurückliegt. Zonenalarm und Live Activity MUST einen verspäteten Wert zur Empfangszeit auswerten, damit er keinen Signalverlust und keine frühere Phase auslöst.

#### Scenario: Verspäteter Wert

- **GIVEN** die Apple Watch als gewählte Quelle
- **WHEN** ein Pulswert mit einer Messzeit von vor 40 s ankommt und jünger als der letzte angenommene ist
- **THEN** übernimmt das iPhone ihn, und die Quelle gilt als verbunden

#### Scenario: Zu alter Wert

- **GIVEN** die Apple Watch als gewählte Quelle
- **WHEN** ein Pulswert mit einer Messzeit von vor mehr als 60 s ankommt
- **THEN** verwirft das iPhone ihn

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

Der Puls MUST in der Pause weiter aufgezeichnet werden. Ein Intervall gilt als pausiert, wenn sein Beginn in einer Pause `[Beginn, Ende)` liegt. Pausierte Intervalle MUST in der Pulskurve grau hinterlegt und gestrichelt erscheinen und MUST NOT in Ø-Puls, Max-Puls und Zeit im Zielbereich zählen. Phasen gelten in aktiver Zeit. RR-Werte aus der Pause MUST fehlen. Energie und Distanz der Uhr MUST NOT aus Pausen zählen. App und Server MUST gleich rechnen.

#### Scenario: Puls in der Pause
- **GIVEN** Intervall 5 s, Zielbereich 120–140, Pulsreihe 130, 170, 125 und eine Pause von 5 bis 10 s
- **WHEN** die Kennzahlen berechnet werden
- **THEN** ist Ø 127,5 bpm, Max 130 bpm und Zeit im Zielbereich 10 s, und die Kurve zeigt 170 gestrichelt im grauen Band

#### Scenario: Phasen nach einer Pause
- **GIVEN** Phase 1 (0–5 s, Ziel 110–130) und Phase 2 (5–10 s, Ziel 150–170), Intervall 5 s, Werte 120, 100 und 160 und eine Pause von 5 bis 10 s
- **WHEN** die Kennzahlen berechnet werden
- **THEN** gilt für den Wert 160 Phase 2, und die Zeit im Zielbereich ist 10 s

#### Scenario: Uhrwerte in der Pause
- **GIVEN** eine Einheit mit der Uhr und einer Pause, in der die Uhr 0,5 km und 30 kcal mehr meldet
- **WHEN** die Einheit gespeichert wird
- **THEN** fehlen diese 0,5 km und 30 kcal in Distanz und Energie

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

Mit der Uhr als Quelle SHALL die Steuerseite der Uhr „Pause“ bzw. „Fortsetzen“ über „Beenden“ anbieten. Pausiert SHALL die Hauptseite „Pausiert“ mit Symbol, die stehende Dauer in Sekundärfarbe und „Fortsetzen“ als Hauptaktion zeigen. Pause und Fortsetzen von der Uhr MUST wie auf dem iPhone wirken; das iPhone verwirft Befehle mit fremder Session-ID oder unpassendem Zustand. Ohne erreichbares iPhone MUST beides deaktiviert sein. Der Puls der Uhr MUST in der Pause weiter ankommen.

#### Scenario: Pause auf der Uhr
- **GIVEN** eine laufende Einheit mit der Uhr als Quelle
- **WHEN** der Nutzer auf der Steuerseite der Uhr „Pause“ tippt
- **THEN** ist die Einheit auf iPhone und Uhr pausiert, die Uhr wechselt auf die Hauptseite und zeigt „Pausiert“ mit „Fortsetzen“, und ihr Puls kommt weiter an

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

### Requirement: Energie einer Cardio-Einheit

Eine Cardio-Einheit MUST ihre Energie nach dem Vorrang aus „Energie je Einheit“ tragen: `power` nur beim Rad-Ergometer mit Ø-Leistung 50–200 W, `heartRate` mit Puls in mindestens 80 % der aktiven Zeit, `speed` bei Gehen 50–100 m/min oder Laufen ab 134 m/min, sonst `met` mit der moderaten MET der Sportart. Pausierte Intervalle MUST NOT zählen. Aus Apple Health übernommene Energie MUST `imported` sein.

#### Scenario: Rad mit Leistung
- **GIVEN** ein Mann, 35 Jahre, 180 cm, 80 kg, 30 Minuten Rad-Ergometer mit Ø 150 W, mit oder ohne Gurt
- **WHEN** die Einheit gespeichert wird
- **THEN** ist die Energie 295 kcal mit Methode `power`

#### Scenario: Rad über dem Gültigkeitsbereich mit Gurt
- **GIVEN** dieselbe Person, 30 Minuten Rad-Ergometer mit Ø 250 W und Puls 140 in jedem 5-s-Wert
- **WHEN** die Einheit gespeichert wird
- **THEN** ist die Energie 366 kcal mit Methode `heartRate`

#### Scenario: Pulsabdeckung an der Grenze
- **GIVEN** dieselbe Person, 30 Minuten Rad-Ergometer ohne Leistung, 288 von 360 Werten mit Puls 140
- **WHEN** die Einheit gespeichert wird
- **THEN** ist die Energie 366 kcal mit Methode `heartRate`; mit 287 Werten wären es 235 kcal mit Methode `met`

#### Scenario: Pause zählt nicht
- **GIVEN** dieselbe Person, 30 Minuten Rad-Ergometer mit Puls 140 und eine Pause von 10 bis 15 Minuten
- **WHEN** die Einheit gespeichert wird
- **THEN** zählen nur 25 aktive Minuten, und die Energie ist 305 kcal mit Methode `heartRate`

#### Scenario: Laufband mit Distanz
- **GIVEN** dieselbe Person, 30 Minuten Laufen mit 5 km ohne Puls
- **WHEN** die Einheit gespeichert wird
- **THEN** ist die Energie 405 kcal mit Methode `speed`

#### Scenario: Rudern ohne Werte
- **GIVEN** dieselbe Person, 30 Minuten Rudergerät ohne Leistung, Puls und Distanz
- **WHEN** die Einheit gespeichert wird
- **THEN** ist die Energie 255 kcal mit Methode `met`

#### Scenario: Aus Apple Health übernommen
- **GIVEN** ein Workout der Apple Watch in Apple Health mit 412 kcal
- **WHEN** die App es als Cardio-Einheit übernimmt
- **THEN** hat die Einheit 412 kcal mit Methode `imported`

### Requirement: Energie von Hand im Cardio-Detail

Eine Eingabe der Energie im Cardio-Detail MUST die Methode `manual` setzen; Leeren des Felds MUST die Schätzung wiederherstellen. Ändern von Distanz oder Ø-Leistung MUST eine Schätzung neu rechnen, während `manual`, `watch` und `imported` unverändert bleiben. Ein unverändertes Energiefeld MUST beim Speichern anderer Werte keine Eingabe von Hand sein.

#### Scenario: Energie von Hand und Leeren
- **GIVEN** eine gespeicherte Einheit mit geschätzter Energie
- **WHEN** der Nutzer im Detail 300 kcal einträgt und später das Feld leert
- **THEN** gilt zuerst 300 kcal mit Methode `manual`, danach wieder die Schätzung

#### Scenario: Distanz nachtragen
- **GIVEN** eine Laufeinheit über 30 Minuten ohne Puls mit Methode `met` und unverändertem Energiefeld
- **WHEN** der Nutzer 5 km einträgt
- **THEN** rechnet die App die Energie mit Methode `speed` neu

#### Scenario: Von Hand bleibt
- **GIVEN** eine Einheit mit 300 kcal Methode `manual`
- **WHEN** der Nutzer die Distanz ändert
- **THEN** bleiben 300 kcal mit Methode `manual`

### Requirement: Energie in der Live-Ansicht

Läuft eine Cardio-Einheit mit Pulsquelle, liegt keine Uhrenergie vor und ist eine Pulsschätzung möglich, MUST die Live-Ansicht unter Dauer, Ø-Puls und Max-Puls die Kachel „Energie ≈ N kcal“ mit der Fußnote „Energie aus Puls geschätzt.“ zeigen. Ohne Pulsquelle oder ohne mögliche Schätzung MUST die Kachel fehlen; in der Pause MUST der Wert stehen bleiben. Mit Uhrenergie gilt „Messwerte der Uhr in der Live-Ansicht“.

#### Scenario: Live mit Gurt
- **GIVEN** eine laufende Rad-Einheit mit Gurt seit 12 Minuten, Puls 140, ein Mann, 35 Jahre, 180 cm, 80 kg
- **WHEN** die Live-Ansicht aktualisiert
- **THEN** zeigt sie „Energie ≈ 147 kcal“ und „Energie aus Puls geschätzt.“, und VoiceOver liest „Energie etwa 147 Kilokalorien, aus Puls geschätzt“

#### Scenario: Live ohne Pulsquelle
- **GIVEN** eine laufende Einheit ohne Pulsquelle
- **WHEN** die Live-Ansicht erscheint
- **THEN** gibt es keine Energie-Kachel

#### Scenario: Pause hält den Wert
- **GIVEN** eine laufende Einheit mit Gurt und der Kachel „Energie ≈ 147 kcal“
- **WHEN** der Nutzer pausiert
- **THEN** bleibt der Wert stehen, bis er fortsetzt

#### Scenario: Uhr misst die Energie
- **GIVEN** eine laufende Einheit mit der Uhr, die Energie liefert
- **WHEN** die Live-Ansicht erscheint
- **THEN** zeigt sie „Energie“ ohne „≈“ und nicht „Energie aus Puls geschätzt.“

### Requirement: Herkunft der Energie im Cardio-Detail

Das Cardio-Detail MUST die Energie mit „≈“ bei Schätzungen und darunter ihre Herkunft zeigen: „Apple Watch“, „aus Leistung geschätzt“, „aus Puls geschätzt“, „aus Tempo geschätzt“, „aus Dauer und Gewicht geschätzt“, „aus Apple Health“ oder „von Hand“. Ohne Energie und ohne Körpergewicht am Tag MUST dort „Gewicht fehlt für die Schätzung“ stehen.

#### Scenario: Herkunft im Detail
- **GIVEN** eine gespeicherte Einheit mit 295 kcal Methode `power`
- **WHEN** der Nutzer das Detail öffnet
- **THEN** zeigt die Zeile „Energie ≈ 295 kcal“ mit „aus Leistung geschätzt“

#### Scenario: Gewicht fehlt im Detail
- **GIVEN** eine gespeicherte Einheit ohne Energie und ohne Check-in-Gewicht
- **WHEN** der Nutzer das Detail öffnet
- **THEN** steht bei Energie „Gewicht fehlt für die Schätzung“

### Requirement: Energie- und Distanzproben ohne Uhrabdeckung

Beim Sichern einer Cardio-Einheit MUST das Workout die Energie als Gesamtenergie tragen. Eine eigene Energie- oder Distanzprobe über Start bis Ende MUST die App nur schreiben, wenn die Methode nicht `watch` ist und im Zeitraum keine Proben dieses Typs von einer Apple Watch liegen, auch nicht aus der ganztägigen Messung. Eine Änderung von Energie oder Methode MUST das Workout ersetzen.

#### Scenario: Ohne Uhr
- **GIVEN** eine Rad-Einheit mit 366 kcal Methode `heartRate` und keine Uhrproben im Zeitraum
- **WHEN** die App sie sichert
- **THEN** trägt das Workout 366 kcal, und eine Energieprobe über die Einheit steht in Apple Health

#### Scenario: Getragene Uhr
- **GIVEN** eine Laufeinheit mit 5 km und geschätzter Energie, im Zeitraum liegen Energie- und Distanzproben einer Apple Watch
- **WHEN** die App sie sichert
- **THEN** trägt das Workout Energie und Distanz, aber die App schreibt keine eigene Energie- oder Distanzprobe

#### Scenario: Methode ändert sich
- **GIVEN** eine exportierte Einheit mit Methode `met`
- **WHEN** der Nutzer eine Energie von Hand einträgt
- **THEN** exportiert die App sie mit höherer Version neu und ersetzt das Workout

### Requirement: Energie und Distanz der Uhr

Läuft die Workout-Sitzung der Uhr für eine Einheit, MUST die Uhr die laufenden Summen aktiver Energie und, falls sie Distanz (Gehen/Laufen, Rad) misst, der Distanz mit der Session-ID der Einheit höchstens alle 5 s, mit jedem Befehl und einmal beim Ende senden. Das iPhone MUST nur Werte der laufenden Einheit annehmen, die endlich, nicht negativ und höchstens 20 000 kcal bzw. 1 000 km sind. Die Uhr MUST das Lesen dieser Typen in ihrer einen Health-Anfrage erfragen.

#### Scenario: Werte während einer Einheit
- **GIVEN** eine laufende Einheit „Laufen“ mit der Uhr als Quelle
- **WHEN** die Uhr 20 s lang neue Summen misst
- **THEN** sendet sie höchstens alle 5 s einen Stand mit Energie, Distanz und der Session-ID der Einheit

#### Scenario: Unplausible oder fremde Werte
- **GIVEN** eine laufende Einheit mit Session-ID `c1`
- **WHEN** das iPhone einen Stand mit Session-ID `c0`, mit −5 kcal, mit 25 000 kcal oder mit 1 200 km empfängt
- **THEN** verwirft es diesen Wert, und die angezeigten und gespeicherten Werte bleiben unverändert

#### Scenario: Health-Freigabe auf der Uhr
- **GIVEN** die Uhr hat bisher nur Puls lesen und Workouts schreiben dürfen
- **WHEN** die nächste Workout-Sitzung der Uhr startet
- **THEN** fragt watchOS einmal nach aktiver Energie und Distanz, danach nicht mehr, solange die Typen gleich bleiben

#### Scenario: Alte und neue App gemischt
- **GIVEN** eine Watch-App ohne Energie und Distanz und ein neues iPhone, oder eine neue Watch-App und ein altes iPhone
- **WHEN** eine Einheit mit der Uhr läuft
- **THEN** fehlen die Uhrwerte ohne Fehler, Puls und Befehle funktionieren wie bisher, und unbekannte Felder werden ignoriert

### Requirement: Zählregel für Uhrwerte

Das iPhone MUST Energie und Distanz der Uhr je Einheit als Summe ihrer Zuwächse zählen; ein Zuwachs zählt mit dem Anteil aktiver Zeit am Zeitraum seit dem vorigen Stand. Eine fallende Summe (neue Sitzung der Uhr) MUST einen neuen Abschnitt beginnen, ohne Gezähltes zu verlieren. Ist die Uhr am Ende nicht erreichbar, MUST der letzte Stand gelten. Der Zwischenstand MUST mit dem Cardio-Entwurf bzw. dem aktiven Training gesichert werden und einen App-Neustart überstehen.

#### Scenario: Pause zählt nicht
- **GIVEN** eine Einheit mit Pause von 600 bis 900 s und Uhrständen 80 kcal bei 600 s, 95 kcal bei 900 s und 135 kcal bei 1 200 s
- **WHEN** das iPhone die Stände zählt
- **THEN** ist die gezählte Energie 120 kcal

#### Scenario: Pausenbeginn zwischen zwei Ständen
- **GIVEN** Uhrstände 80 kcal bei 600 s und 90 kcal bei 620 s und eine Pause ab 610 s
- **WHEN** das iPhone die Stände zählt
- **THEN** zählt vom Zuwachs von 10 kcal die Hälfte, und die gezählte Energie ist 85 kcal

#### Scenario: Neustart der Uhrsitzung
- **GIVEN** gezählte 120 kcal beim Stand 120 kcal
- **WHEN** die Uhr nach einem Neustart ihrer Sitzung 10 kcal und danach 30 kcal meldet
- **THEN** ist die gezählte Energie 150 kcal

#### Scenario: App-Neustart während der Einheit
- **GIVEN** gezählte 120 kcal beim Stand 120 kcal, und die App wird beendet
- **WHEN** die App neu startet und die Uhr 140 kcal meldet
- **THEN** ist die gezählte Energie 140 kcal

#### Scenario: Uhr am Ende nicht erreichbar
- **GIVEN** der letzte Stand der Uhr ergab 212 kcal, danach erreicht keine Nachricht mehr das iPhone
- **WHEN** der Nutzer die Einheit auf dem iPhone beendet
- **THEN** gelten 212 kcal

### Requirement: Cardio speichert Uhrwerte

Liegt beim Beenden einer Cardio-Einheit Uhrenergie vor, MUST die Einheit `energyMethod = watch` und die gezählte Energie auf ganze kcal tragen. Hat die Uhr eine Distanz über 0 geliefert, MUST die Einheit sie auf den Meter als Distanz tragen; eine spätere Eingabe von Hand ersetzt sie, und eine Quelle mit höherem Rang (etwa eine aufgezeichnete Strecke) MUST sich ohne Umbau davor einordnen lassen. Ohne Uhrwerte MUST das Speichern unverändert bleiben.

#### Scenario: Laufen mit Uhr gespeichert
- **GIVEN** eine Einheit „Laufen“ mit gezählten 211,6 kcal und 3 421,4 m der Uhr
- **WHEN** der Nutzer die Einheit beendet
- **THEN** speichert die App 212 kcal mit Methode `watch` und 3,421 km

#### Scenario: Rudern ohne Distanz
- **GIVEN** eine Einheit „Rudergerät“ mit gezählten 150 kcal und ohne Distanz der Uhr
- **WHEN** der Nutzer die Einheit beendet
- **THEN** speichert die App 150 kcal mit Methode `watch` und keine Distanz

### Requirement: Messwerte der Uhr in der Live-Ansicht

Liegt Uhrenergie vor, MUST die Live-Ansicht unter Dauer, Ø-Puls und Max-Puls „Energie N kcal“ und bei Uhrdistanz über 0 ohne Strecke „Distanz X km“ ohne „≈“ zeigen, mit der Fußnote „Energie und Distanz misst die Apple Watch; Pausen zählen nicht mit.“ Ohne Uhrdistanz MUST nur deren Zeile fehlen. In der Pause und ohne erreichbare Uhr MUST der letzte Wert stehen bleiben. Bis Textgröße 2,0 MUST nichts überlaufen; ab 1,5 stehen Beschriftung und Wert untereinander.

#### Scenario: Laufen mit Uhr
- **GIVEN** eine laufende Einheit „Laufen“ ohne Strecke mit gezählten 212 kcal und 3 420 m der Uhr
- **WHEN** die Live-Ansicht aktualisiert
- **THEN** zeigt sie „Energie 212 kcal“, „Distanz 3,42 km“ und die Fußnote, und VoiceOver liest „Energie 212 Kilokalorien“ und „Distanz 3,42 Kilometer“

#### Scenario: Keine Distanz von der Uhr
- **GIVEN** eine laufende Einheit „Rudergerät“ mit Uhrenergie und ohne Uhrdistanz
- **WHEN** die Live-Ansicht erscheint
- **THEN** zeigt sie „Energie“ und die Fußnote, aber keine Zeile „Distanz“

#### Scenario: Pause hält die Uhrwerte
- **GIVEN** eine laufende Einheit mit „Energie 212 kcal“
- **WHEN** der Nutzer pausiert und die Uhr weiter Zuwächse meldet
- **THEN** bleibt „Energie 212 kcal“ stehen, bis er fortsetzt

#### Scenario: Strecke und Uhr
- **GIVEN** eine laufende Einheit „Laufen“ mit Strecke, Uhrenergie 212 kcal und Uhrdistanz 3 420 m
- **WHEN** die Live-Ansicht aktualisiert
- **THEN** zeigt sie die Distanz der Strecke in der Kachel „Distanz“, „Energie 212 kcal“ ohne Zeile „Distanz“ der Uhr und die Fußnote „Energie misst die Apple Watch; Pausen zählen nicht mit.“

### Requirement: Abgedunkelte Uhr

Bei abgedunkeltem Display MUST die Uhr Hauptwert und Fußzeile gedimmt zeigen, ohne Knöpfe, Seitenpunkte und Farbflächen; das Zonenband steht nur als Kontur, das Wort der Zone bleibt. Text MUST auf schwarzem Grund lesbar bleiben; einen zonenfarbigen Hintergrund gibt es in keinem Zustand.

#### Scenario: Handgelenk gesenkt in Cardio
- **GIVEN** eine laufende Einheit in Zone 3
- **WHEN** der Nutzer das Handgelenk senkt und das Display abdunkelt
- **THEN** zeigt die Uhr Dauer, Zonenband als Kontur, „Zone 3“ und die Fußzeile gedimmt, ohne Knöpfe und Seitenpunkte

### Requirement: Erholung und Ruhemessung auf der Uhr

In der Erholung SHALL die Hauptseite groß den Puls und „Ruhig bleiben · noch m:ss“ bis 60 s nach dem Ende der Einheit zeigen, in der Ruhemessung groß den Puls und „Ruhig sitzen bleiben.“; beide ohne Hauptaktion und ohne Fußzeile.

#### Scenario: Erholung nach dem Laufen
- **GIVEN** der Nutzer hat eine Einheit vor 22 s beendet, Puls 131
- **WHEN** die Uhr die Erholung zeigt
- **THEN** steht groß „131“ und darunter „Ruhig bleiben · noch 0:38“

#### Scenario: Ruhemessung
- **GIVEN** eine laufende Ruhemessung mit der Uhr, Puls 58
- **WHEN** die Uhr die Messung zeigt
- **THEN** steht groß „58“ und darunter „Ruhig sitzen bleiben.“

### Requirement: Liste der Sportarten

Erlaubt MUST genau diese Wire-Namen sein:

| Wire | Label | Leistung | Indoor |
|---|---|---|---|
| `IndoorCycling`, `Rowing`, `SkiErgometer` | Rad-Ergometer, Rudergerät, Ski-Ergometer | ja | ja |
| `Running`, `Walking`, `Hiking`, `OutdoorCycling` | Laufen, Gehen, Wandern, Rad draußen | nein | nein |
| `Elliptical`, `StairStepper`, `Treadmill` | Crosstrainer, Stepper, Laufband | nein | ja |

#### Scenario: Wanderung speichern
- **GIVEN** eine beendete Einheit mit Sportart `Hiking` ohne Leistung
- **WHEN** die App sie sendet
- **THEN** speichert der Server sie, und Tagebuch und Detail zeigen „Wandern“

#### Scenario: Rad draußen ohne Leistung
- **GIVEN** eine Einheit mit Sportart `OutdoorCycling` und Ø-Leistung 180 W
- **WHEN** die App sie sendet
- **THEN** lehnt der Server mit `validation_failed` ab

#### Scenario: Laufband speichern
- **GIVEN** das Start-Sheet mit Gerät „Laufband“
- **WHEN** der Nutzer es ansieht, startet und die Einheit beendet
- **THEN** fehlt die Zeile „Strecke aufzeichnen“, die Einheit läuft ohne Standort, und der Server speichert sie mit Sportart `Treadmill`
- **AND** die Schalterwahl für „Laufen“ bleibt unverändert

### Requirement: Strecke aufzeichnen im Start-Sheet

Für `Running`, `Walking`, `Hiking` und `OutdoorCycling` (Sportarten mit GPS) SHALL das Start-Sheet die Zeile „Strecke aufzeichnen“ mit Untertitel „GPS · nur während der Einheit“ und Schalter zeigen, standardmäßig an und je Sportart lokal gemerkt; für andere Sportarten MUST sie fehlen. Mit Schalter aus MUST die Einheit wie bisher ohne Standort laufen. Die Auswahl „Gerät“ MUST „Wandern“ und „Rad draußen“ anbieten.

#### Scenario: Laufband
- **GIVEN** das Start-Sheet mit Gerät „Laufen“ und „Strecke aufzeichnen“ an
- **WHEN** der Nutzer den Schalter ausschaltet und startet
- **THEN** läuft eine Laufeinheit ohne Strecke, und das nächste Start-Sheet für „Laufen“ zeigt den Schalter aus

#### Scenario: Rudergerät
- **GIVEN** das Start-Sheet mit Gerät „Rudergerät“
- **WHEN** der Nutzer es ansieht
- **THEN** fehlt die Zeile „Strecke aufzeichnen“

### Requirement: Standortberechtigung

Startet eine Einheit mit „Strecke aufzeichnen“, MUST die App die Standortfreigabe „Beim Verwenden“ anfragen, solange iOS noch nicht gefragt hat. Ist sie abgelehnt, eingeschränkt oder ohne „Genauer Standort“, MUST der Schalter ausgehen, das Sheet „Standort nicht freigegeben“, „Ohne Standortfreigabe zeichnet Gainer keine Strecke auf.“ mit „Einstellungen öffnen“ zeigen und „Ohne Strecke starten“ anbieten.

#### Scenario: Erste Aufzeichnung
- **GIVEN** iOS hat Gainer noch nie nach dem Standort gefragt
- **WHEN** der Nutzer eine Laufeinheit mit Strecke startet
- **THEN** erscheint der Systemdialog mit dem Text „Gainer zeichnet während einer Outdoor-Einheit deine Strecke auf, für Karte, Distanz, Tempo und Splits.“

#### Scenario: Freigabe abgelehnt
- **GIVEN** der Nutzer lehnt die Standortfreigabe ab
- **WHEN** das Start-Sheet erneut erscheint
- **THEN** ist der Schalter aus, der Hinweis mit „Einstellungen öffnen“ steht da, und „Ohne Strecke starten“ startet die Einheit ohne Strecke

#### Scenario: Ungenauer Standort
- **GIVEN** die Freigabe „Beim Verwenden“ mit ausgeschaltetem „Genauer Standort“
- **WHEN** der Nutzer eine Einheit mit Strecke starten will
- **THEN** zeigt das Sheet den Hinweis samt „Für Strecken braucht Gainer „Genauer Standort“.“ und startet ohne Strecke erst nach „Ohne Strecke starten“

### Requirement: GPS-Aufzeichnung

Das iPhone MUST den Standort nur zwischen Start und Ende einer Einheit mit Strecke lesen, auch im Hintergrund. Es MUST Orte mit Genauigkeit über 25 m, unter dem Mindestabstand (5 m zu Fuß, 10 m Rad draußen) und Sprünge über 12 m/s zu Fuß bzw. 25 m/s auf dem Rad verwerfen. In der Pause MUST es keine Punkte speichern. Nach einem Neustart der App MUST die Aufzeichnung mit allen bisherigen Punkten weiterlaufen.

#### Scenario: Ungenauer Ort
- **GIVEN** eine laufende Einheit mit Strecke
- **WHEN** iOS einen Ort mit 40 m Genauigkeit meldet
- **THEN** speichert der Recorder keinen Punkt

#### Scenario: Sprung
- **GIVEN** der letzte Punkt liegt 1 s zurück
- **WHEN** ein Ort 30 m entfernt zu Fuß gemeldet wird
- **THEN** wird er verworfen

#### Scenario: Pause
- **GIVEN** eine laufende Einheit mit Strecke
- **WHEN** der Nutzer pausiert, 200 m geht und fortsetzt
- **THEN** kommen in der Pause keine Punkte hinzu, und die 200 m zählen nicht zur Distanz

#### Scenario: App beendet
- **GIVEN** eine Einheit mit 412 gespeicherten Punkten
- **WHEN** die App beendet und neu geöffnet wird
- **THEN** zeigt die Live-Ansicht die bisherige Strecke, und neue Punkte kommen hinzu

### Requirement: GPS-Zustand live

Die Live-Ansicht MUST oben rechts den GPS-Zustand zeigen: „GPS sucht …“ ohne Ort, mit Ort älter als 10 s oder Genauigkeit über 25 m, „GPS schwach“ bei 10–25 m und „GPS gut“ bei höchstens 10 m. Der Start MUST auch ohne Ort möglich sein; Punkte zählen ab dem ersten Ort mit höchstens 25 m.

#### Scenario: Start ohne Fix
- **GIVEN** der Nutzer startet im Treppenhaus ohne Ort
- **WHEN** die Live-Ansicht erscheint
- **THEN** läuft die Dauer, und oben steht „GPS sucht …“

#### Scenario: Guter Empfang
- **GIVEN** der letzte Ort hat 6 m Genauigkeit
- **WHEN** die Live-Ansicht aktualisiert
- **THEN** steht oben „GPS gut“, und VoiceOver liest „GPS gut“

### Requirement: Auto-Pause

Die Cardio-Einstellungen SHALL im Abschnitt „Draußen“ vor „Sprache“ den Schalter „Auto-Pause“ (Standard aus) haben. Ist er an, MUST eine Einheit mit Strecke nach 8 s unter 0,6 m/s zu Fuß bzw. 1,5 m/s auf dem Rad pausieren und nach 3 s darüber fortsetzen. Sie MUST die vorhandenen Pausen nutzen und „Automatisch pausiert · seit m:ss“ zeigen. Eine Pause von Hand MUST NOT automatisch enden.

#### Scenario: Ampel
- **GIVEN** Auto-Pause an und ein Lauf mit Strecke
- **WHEN** der Nutzer 30 s an einer Ampel steht und weiterläuft
- **THEN** pausiert die Einheit 8 s nach dem Stehenbleiben, zeigt 24 s später „Automatisch pausiert · seit 0:24“ und setzt 3 s nach dem Loslaufen fort

#### Scenario: Pause von Hand
- **GIVEN** Auto-Pause an und der Nutzer hat von Hand pausiert
- **WHEN** er weiterläuft
- **THEN** bleibt die Einheit pausiert, bis er „Fortsetzen“ tippt

#### Scenario: Standard aus
- **GIVEN** frische Einstellungen
- **WHEN** der Nutzer an einer Ampel steht
- **THEN** pausiert die Einheit nicht

### Requirement: Live-Seiten mit Strecke

Eine Einheit mit Strecke SHALL die Seiten „Werte“ und „Karte“ haben. „Werte“ MUST Dauer, Distanz, Tempo aktuell und Ø (Rad km/h), Puls mit Zone und den letzten vollen Kilometer zeigen. „Karte“ MUST die Linie mit Position zeigen und ohne Netz die Linie auf leerem Grund mit „Karte ohne Verbindung. Die Aufzeichnung läuft weiter.“ Ab Textgröße 1,3 MUST die Kacheln untereinander stehen.

#### Scenario: Werte beim Laufen
- **GIVEN** ein Lauf mit 4,21 km, aktuell 5:12 pro km und Ø 5:20 pro km
- **WHEN** die Seite „Werte“ aktualisiert
- **THEN** zeigt sie „4,21 km“, „5:12 /km“, „5:20 /km“ und „Letzter Kilometer · km 4 · 5:08“, und VoiceOver liest „Tempo 5 Minuten 12 pro Kilometer“

#### Scenario: Rad
- **GIVEN** eine Radtour mit 28,4 km/h aktuell
- **WHEN** die Seite „Werte“ aktualisiert
- **THEN** zeigt sie „28,4 km/h“ statt eines Tempos pro Kilometer

#### Scenario: Ohne Netz
- **GIVEN** eine laufende Einheit mit Strecke ohne Netzverbindung
- **WHEN** der Nutzer zur Seite „Karte“ wischt
- **THEN** sieht er die Linie auf leerem Grund und den Hinweis, und die Aufzeichnung läuft weiter

### Requirement: Kilometeransage

Sind Sprachansagen an, SHALL die App bei einer Einheit mit Strecke jeden vollen Kilometer genau einmal ansagen, zu Fuß mit Tempo des Kilometers und Puls, auf dem Rad mit Ø-Geschwindigkeit des Kilometers, auch bei gesperrtem Bildschirm. Ohne Pulssignal MUST der Puls entfallen.

#### Scenario: Lauf
- **GIVEN** Sprachansagen an und ein Lauf mit Puls 152
- **WHEN** der dritte Kilometer in 5:12 voll ist
- **THEN** sagt die App „Kilometer 3, 5:12 pro Kilometer, Puls 152.“

#### Scenario: Rad
- **GIVEN** Sprachansagen an und eine Radtour
- **WHEN** der zehnte Kilometer mit 28 km/h voll ist
- **THEN** sagt die App „Kilometer 10, 28 km/h.“

#### Scenario: Ansagen aus
- **GIVEN** Sprachansagen aus
- **WHEN** ein Kilometer voll ist
- **THEN** sagt die App nichts

### Requirement: Distanz mit Strecke

Hat eine Einheit eine Strecke, MUST ihre Distanz aus der Strecke kommen und die Uhrdistanz nicht übernommen werden; während der Einheit MUST die Uhr die GPS-Distanz zeigen. Die Distanz einer solchen Einheit MUST NOT von Hand änderbar sein; der Server MUST eine geänderte Distanz mit `validation_failed` ablehnen.

#### Scenario: Uhr und GPS
- **GIVEN** ein Lauf mit Strecke über 5 032 m und Uhrdistanz 5 180 m
- **WHEN** der Nutzer beendet
- **THEN** speichert die App 5,032 km, und die Uhr zeigte während des Laufs die GPS-Distanz

#### Scenario: Distanz ändern
- **GIVEN** eine gespeicherte Einheit mit Strecke
- **WHEN** eine Änderung mit anderer Distanz beim Server ankommt
- **THEN** lehnt er sie mit `validation_failed` ab

### Requirement: Splits, Höhe und Bestzeiten

Beim Beenden MUST die App aus der Strecke (höchstens 15.000 Punkte, sonst ausgedünnt) Distanz, Anstieg, Abstieg, Splits je vollem Kilometer plus Rest und Bestzeiten (Laufen 1, 5, 10 km, Halbmarathon, Marathon; Rad 10, 20, 40 km) berechnen, wie `contracts/fixtures/gps-track.json` festlegt, und mit der Einheit synchronisieren. Der Server MUST unplausible Werte mit `validation_failed` ablehnen.

#### Scenario: Werte der Fixture
- **GIVEN** die Strecken der Fixture samt Pausen und Puls
- **WHEN** App und Server die Werte berechnen bzw. ausdünnen
- **THEN** stimmen Distanz, Splits, Höhe, Bestzeiten und die verbleibenden Punkte mit der Fixture überein

#### Scenario: Unplausible Splits
- **GIVEN** eine Einheit über 3,2 km mit Splits, deren Summe 4 000 m ergibt
- **WHEN** die App sie sendet
- **THEN** lehnt der Server mit `validation_failed` ab

### Requirement: Strecke speichern und abrufen

Die Strecke MUST außerhalb des Sync-Payloads gespeichert werden: Nach bestätigtem Push lädt die App sie mit `PUT /api/v1/cardio-sessions/{id}/track` hoch und wiederholt vorübergehende Fehler mit Backoff über Neustarts. Gleiche Strecke MUST `204`, eine andere `409 track_immutable`, eine fremde oder unbekannte Einheit `404` ergeben. Andere Geräte MUST sie beim Öffnen des Details abrufen. Sie MUST mit der Einheit gelöscht werden.

#### Scenario: Zweites Gerät
- **GIVEN** eine auf dem iPhone A aufgezeichnete und hochgeladene Strecke
- **WHEN** der Nutzer auf iPhone B das Detail öffnet
- **THEN** lädt B die Strecke und zeigt Karte und Splits

#### Scenario: Offline beendet
- **GIVEN** ein Lauf mit Strecke wird offline beendet
- **WHEN** die App später Netz hat und synchronisiert
- **THEN** lädt sie die Strecke nach der Einheit hoch, auch wenn die App dazwischen neu gestartet wurde

#### Scenario: Fremde Einheit
- **GIVEN** Nutzer A besitzt die Einheit X
- **WHEN** Nutzer B `PUT` oder `GET` für die Strecke von X aufruft
- **THEN** antwortet der Server mit `404`

#### Scenario: Zweite andere Strecke
- **GIVEN** die Einheit X hat eine Strecke
- **WHEN** die App eine andere Strecke für X hochlädt
- **THEN** antwortet der Server mit `409` und Code `track_immutable`

#### Scenario: Einheit gelöscht
- **GIVEN** eine Einheit mit Strecke
- **WHEN** der Nutzer sie löscht
- **THEN** sind Einheit und Strecke auf Gerät und Server entfernt

### Requirement: Abgelehnte Strecke nicht wiederholen

Lehnt der Server eine Strecke dauerhaft ab (`400`), MUST die App den Upload ohne weitere Versuche beenden und die Strecke auf dem Gerät für Detail und Export behalten. `404` MUST mit Backoff warten, bis der nächste Pull eine dort gelöschte Einheit samt Strecke entfernt.

#### Scenario: Strecke dauerhaft abgelehnt
- **GIVEN** eine bestätigte Einheit, deren Strecke der Server mit `400` ablehnt
- **WHEN** die App danach erneut synchronisiert
- **THEN** sendet sie die Strecke nicht noch einmal, und sie bleibt auf dem Gerät für Detail und Export

### Requirement: Detail mit Strecke

Das Detail einer Einheit mit Strecke SHALL Distanz „· GPS“, aktive Zeit, Ø-Tempo (Rad km/h), Anstieg, Ø-Puls und Energie mit Herkunft, eine Karte mit Linie nach Tempo gefärbt, Kilometermarken, Start und Ziel (Antippen öffnet Vollbild), Splits mit schnellstem Kilometer, Höhenprofil und Bestzeiten mit „Neue Bestzeit“ zeigen. Ist die Strecke weder lokal noch abrufbar, MUST „Strecke ohne Verbindung nicht verfügbar“ stehen.

#### Scenario: Splits
- **GIVEN** ein Lauf über 5,3 km mit schnellstem Kilometer 3 in 4:58
- **WHEN** der Nutzer das Detail öffnet
- **THEN** zeigt die Tabelle fünf Kilometer und den Rest 0,3 km, und Kilometer 3 ist hervorgehoben

#### Scenario: Neue Bestzeit
- **GIVEN** frühere Läufe mit bester 5-km-Zeit 25:40
- **WHEN** der Nutzer einen Lauf mit 5 km in 24:58 öffnet
- **THEN** steht bei „5 km · 24:58“ „Neue Bestzeit“

#### Scenario: Strecke nicht verfügbar
- **GIVEN** eine Einheit mit Strecke auf einem zweiten Gerät ohne Netz
- **WHEN** der Nutzer das Detail öffnet
- **THEN** zeigt es Splits und Kennzahlen und statt der Karte „Strecke ohne Verbindung nicht verfügbar“

### Requirement: Route in Apple Health

Der automatische Export MUST eine Einheit mit Strecke als Outdoor-Workout mit `HKWorkoutRoute`, Distanz, Energie und Puls sichern und beim Ersetzen die Route der alten Version mit entfernen. Ohne Freigabe für Routen MUST er ohne Route sichern und „In Apple Health gesichert (ohne Strecke)“ zeigen. Fehlt die Strecke auf dem Gerät und ist nicht abrufbar, MUST er es erneut versuchen und 7 Tage nach Ende ohne Route sichern.

#### Scenario: Lauf mit Route
- **GIVEN** „Trainings automatisch sichern“ an und alle Freigaben
- **WHEN** der Nutzer einen Lauf mit Strecke beendet
- **THEN** hat Apple Health das Workout mit Route, und das Detail zeigt „In Apple Health gesichert (mit Strecke)“

#### Scenario: Erneuter Export
- **GIVEN** ein exportierter Lauf mit Route
- **WHEN** der Nutzer die Energie ändert
- **THEN** ersetzt der Export Workout und Route, ohne eine Dublette zu hinterlassen

#### Scenario: Route nicht freigegeben
- **GIVEN** Workouts sind freigegeben, Routen nicht
- **WHEN** ein Lauf mit Strecke exportiert wird
- **THEN** sichert die App das Workout ohne Route und zeigt „In Apple Health gesichert (ohne Strecke)“

### Requirement: Nachgetragene Einheiten

Eine über den Assistenten nachgetragene Einheit (Quelle `manual`) MUST in Tagebuch, Kalender, Statistiken und Detailansicht wie jede andere erscheinen. Die Detailansicht MUST an der Stelle der Import-Zeile die Zeile „Nachgetragen“ mit dem Namen der App zeigen und Apple-Health- und Strava-Zeilen behalten. Ohne Signal in der Pulsreihe MUST der gespeicherte Ø-Puls als „Ø … bpm“ erscheinen; ohne ihn fehlt die Angabe. Der Health-Import MUST sie wie jede Einheit als belegt zählen.

#### Scenario: Herkunft in der Detailansicht
- **GIVEN** ein über Claude nachgetragener Lauf
- **WHEN** der Nutzer die Detailansicht öffnet
- **THEN** steht dort „Nachgetragen“ mit „Claude“, darunter „In Apple Health sichern“ und bei verbundenem Strava „An Strava senden“

#### Scenario: Ø-Puls ohne Pulsreihe
- **GIVEN** ein nachgetragener Lauf mit 30 min und Ø-Puls 140, aber ohne Pulsreihe
- **WHEN** der Nutzer Trainings-Tagebuch, Kalender und Detailansicht öffnet
- **THEN** steht in Tagebuch und Kalender neben der Dauer „Ø 140 bpm“, und die Kennzahlen zeigen beim Ø-Puls „140 bpm“
- **AND** ein nachgetragener Lauf ohne Ø-Puls zeigt nur die Dauer und in den Kennzahlen „–“, nie „Ø 0 bpm“

#### Scenario: Späterer Import desselben Laufs
- **GIVEN** ein nachgetragener Lauf von gestern 18:00 bis 18:30
- **WHEN** Apple Health später das Workout der Uhr von 18:01 bis 18:31 liefert
- **THEN** überspringt die App es als Überschneidung (`skippedOverlap`), und es bleibt bei der nachgetragenen Einheit

### Requirement: Intervall-Vorlagen im Sync

Jede eigene Vorlage MUST eine kontogebundene Ressource `CardioTemplate` mit GUID sein: Name 1–100 Zeichen nach Trim (nicht eindeutig), 1–30 Phasen mit Name 1–60 Zeichen nach Trim, Dauer 30–3600 s, zusammen höchstens 14 400 s, Ziel `none`, `zone` 1–5 oder `bpm` 40–230 mit unten < oben. Höchstens 50 je Konto beim Anlegen. Ungültiges und die Grenze MUST `validation_failed` ergeben. Löschen entfernt die Vorlage; gespeicherte Einheiten bleiben. Mitgelieferte Vorlagen MUST nie synchronisiert werden.

#### Scenario: Grenzen gleich auf App und Server
- **GIVEN** die Fälle der Fixture `contracts/fixtures/cardio-templates.json`, etwa Name mit 101 Zeichen, Phase mit 29 s, 31 Phasen, Summe 14 401 s, Zone 6, 39–120 bpm oder Zieltyp `pace`
- **WHEN** App und Server sie prüfen
- **THEN** lehnen beide genau die ungültigen Fälle ab, und der Server antwortet auf eine solche Mutation mit 422 `validation_failed` und Feldfehlern

#### Scenario: 51. Vorlage
- **GIVEN** Nutzer A hat 50 eigene Vorlagen auf dem Server
- **WHEN** eine Mutation eine 51. anlegt
- **THEN** antwortet der Server mit `validation_failed`, eine Änderung einer der 50 gelingt, und nach einem Löschen gelingt das Anlegen

#### Scenario: Wiederholte Mutation
- **GIVEN** das Telefon hat offline „Schwelle 3×10“ angelegt
- **WHEN** es online die Mutation sendet und sie nach einer Zeitüberschreitung mit derselben Mutation-ID wiederholt
- **THEN** gibt es die Vorlage einmal in Version 1

#### Scenario: Fremde Vorlage
- **GIVEN** Nutzer B hat die Vorlage mit ID X
- **WHEN** Nutzer A eine Änderung oder Löschung von X sendet
- **THEN** antwortet der Server wie bei einer unbekannten ID, und die Vorlage von Nutzer B bleibt unverändert

#### Scenario: Reihenfolge
- **GIVEN** Nutzer A hat „B-Programm“ vor „A-Programm“ angelegt, beide sind auf dem Server, und eine dritte Vorlage wartet noch in der Outbox
- **WHEN** die App die Liste „Eigene“ zeigt
- **THEN** stehen „B-Programm“, „A-Programm“ und danach die wartende Vorlage

#### Scenario: Einheit bleibt nach Löschen der Vorlage
- **GIVEN** eine Einheit wurde mit „Schwelle 3×10“ aufgezeichnet
- **WHEN** der Nutzer die Vorlage ändert oder löscht
- **THEN** behält die Einheit Vorlagenname und Phasen

#### Scenario: Mitgelieferte Vorlage
- **GIVEN** die App zeigt „4×4 (Norwegisch)“ unter „Mitgeliefert“
- **WHEN** der Nutzer sie lange drückt
- **THEN** bietet die App nur „Duplizieren“ an, und die Outbox enthält keine Mutation für sie

### Requirement: Übernahme der Gerätevorlagen

Die App MUST die bisher nur auf dem Gerät gespeicherten eigenen Vorlagen einmal je Konto und Gerät nach dem ersten vollständigen Pull mit Protokoll 19 in ihrer Reihenfolge als `CardioTemplate` übernehmen und `lastTemplateId` umschreiben. Eine inhaltsgleiche Vorlage (Name nach Trim ohne Groß-/Kleinschreibung gleich, Phasen identisch) MUST NOT verdoppelt werden. Bis zur Übernahme MUST der alte Gerätespeicher unverändert gelten. Die Übernahme MUST nichts verwerfen.

#### Scenario: Online übernommen
- **GIVEN** ein Gerät hat drei alte Vorlagen „A“, „B“, „C“ und zuletzt „B“ genutzt
- **WHEN** der erste Pull mit Protokoll 19 abgeschlossen ist
- **THEN** stehen „A“, „B“, „C“ in dieser Reihenfolge als synchronisierte Vorlagen in „Eigene“, `cardioPreferences` enthält keinen Schlüssel `templates` mehr, und das Start-Sheet wählt „B“ vor

#### Scenario: Erster Start offline
- **GIVEN** das Gerät startet nach dem Update ohne Netz
- **WHEN** der Nutzer eine alte Vorlage ändert und danach das Wochenziel ändert
- **THEN** bleiben alle alten Vorlagen samt Änderung nutzbar, und nach dem ersten Pull werden sie übernommen

#### Scenario: Inhaltsgleich auf zwei Geräten
- **GIVEN** Gerät A hat „Schwelle“ schon übernommen, und Gerät B hat eine alte Vorlage „schwelle “ mit denselben Phasen und eine „Schwelle“ mit anderen Phasen
- **WHEN** Gerät B übernimmt
- **THEN** gibt es genau zwei Vorlagen „Schwelle“, und eine auf „schwelle “ zeigende `lastTemplateId` zeigt auf die von Gerät A

#### Scenario: Abbruch und neuer Lauf
- **GIVEN** die Übernahme brach nach der zweiten von drei Vorlagen ab
- **WHEN** sie erneut läuft
- **THEN** gibt es jede der drei Vorlagen genau einmal

#### Scenario: Kontowechsel
- **GIVEN** Konto A hat alte Vorlagen auf dem Gerät, Konto B nicht
- **WHEN** sich Konto B auf dem Gerät anmeldet und synchronisiert
- **THEN** hat Konto B keine Vorlagen von Konto A

#### Scenario: Gerät ist nicht Schreibgerät
- **GIVEN** das Gerät mit alten Vorlagen ist nicht Schreibgerät
- **WHEN** der erste Pull abgeschlossen ist
- **THEN** zeigt es die übernommenen Vorlagen sofort, und ihre Einträge warten in der Outbox, bis es Schreibgerät ist

#### Scenario: Zusammen mehr als 50
- **GIVEN** der Server hat 48 Vorlagen, und das Gerät übernimmt 5 weitere
- **WHEN** das Gerät synchronisiert
- **THEN** nimmt der Server zwei an, die übrigen drei stehen als abgelehnt in der Konfliktliste und bleiben lokal erhalten, bis der Nutzer sie verwirft

### Requirement: Steigung auf dem Laufband

Eine Einheit `Treadmill` SHALL eine optionale Ø-Steigung `inclinePercent` von 0 bis 30 % mit höchstens einer Nachkommastelle tragen; bei anderen Sportarten oder außerhalb der Grenzen MUST der Server mit `validation_failed` ablehnen. Das Sheet „Werte“ einer Laufband-Einheit MUST nach „Distanz“ die Zeile „Ø-Steigung“ in % zeigen, leer heißt keine Angabe. Das Detail MUST „Ø-Steigung 2,0 %“ zeigen. Live-Ansicht und Uhr erfassen keine Steigung.

#### Scenario: Steigung eintragen
- **GIVEN** eine Laufband-Einheit ohne Steigung
- **WHEN** der Nutzer im Sheet „Werte“ bei „Ø-Steigung“ 2 einträgt und sichert
- **THEN** speichert der Server 2,0 %, und das Detail zeigt „Ø-Steigung 2,0 %“

#### Scenario: Steigung außerhalb der Grenzen oder beim Laufen
- **GIVEN** eine Laufband-Einheit mit 31 % oder eine Laufeinheit mit 2 %
- **WHEN** die App sie sendet
- **THEN** lehnt der Server mit `validation_failed` ab, und die App zeigt den Fehler am Feld

### Requirement: Energie auf dem Laufband

`speed` MUST auch für `Treadmill` gelten, mit G = `inclinePercent` / 100 (ohne Angabe 0): Gehen 50–100 m/min VO2 = 0,1·v + 1,8·v·G + 3,5, Laufen ab 134 m/min VO2 = 0,2·v + 0,9·v·G + 3,5, sonst keine `speed`-Schätzung (ACSM 2021). `Running` und `Walking` rechnen mit G = 0. Die moderate MET des Laufbands ist 4,8. App und Server MUST gleich rechnen (`contracts/fixtures/unit-energy.json`).

#### Scenario: Laufband mit Steigung
- **GIVEN** ein Mann, 35 Jahre, 180 cm, 80 kg, 30 Minuten Laufband mit 5 km und 2 % ohne Puls
- **WHEN** die Einheit gespeichert wird
- **THEN** ist die Energie 441 kcal mit Methode `speed`; ohne Steigung 405 kcal

#### Scenario: Steiler Gang
- **GIVEN** dieselbe Person, 30 Minuten Laufband mit 2,5 km und 10 %
- **WHEN** die Einheit gespeichert wird
- **THEN** ist die Energie 285 kcal mit Methode `speed`

#### Scenario: Laufband ohne Werte
- **GIVEN** dieselbe Person, 30 Minuten Laufband ohne Distanz und Puls
- **WHEN** die Einheit gespeichert wird
- **THEN** ist die Energie 155 kcal mit Methode `met`

### Requirement: Laufband in Apple Health

Der Export MUST eine Einheit `Treadmill` als Lauf (`.running`) mit `HKMetadataKeyIndoorWorkout` true, Distanzprobe `distanceWalkingRunning` und ohne Route sichern; die Uhr startet sie als `.running` indoor. Beim Import MUST ein neues Lauf- oder Geh-Workout mit Indoor-Kennzeichen `Treadmill` werden. Bereits importierte Einheiten MUST unverändert bleiben; Wandern bleibt `Hiking`.

#### Scenario: Indoor-Lauf importieren
- **GIVEN** in Apple Health ein neues Lauf-Workout und ein neues Geh-Workout mit Indoor-Kennzeichen
- **WHEN** die App importiert
- **THEN** entstehen zwei Einheiten `Treadmill`

#### Scenario: Bereits importierter Indoor-Lauf
- **GIVEN** ein Indoor-Lauf, den Gainer schon als `Running` importiert hat
- **WHEN** die App erneut importiert
- **THEN** bleibt die Einheit `Running`

### Requirement: Aufbau der Watch-App mit Start draußen

Bei laufender Einheit SHALL die Watch-App rechts die Hauptseite zeigen, mit der sie öffnet, links die Steuerseite mit seltenen Aktionen; ohne solche Aktionen nur die Hauptseite. Bei neuer Session-ID, neuem Zustandstyp und nach jeder Aktion der Steuerseite MUST sie auf die Hauptseite wechseln. Die Hauptseite zeigt Titel, groß die Hauptinfo, höchstens eine Hauptaktion und unten die Fußzeile; in großer Schrift darf sie scrollen. Im Leerlauf MUST sie „Draußen starten“ zeigen.

#### Scenario: Öffnen auf der Hauptseite
- **GIVEN** die Uhr zeigt die Steuerseite einer Cardio-Einheit
- **WHEN** der Nutzer die Einheit am iPhone beendet und die Erholung beginnt
- **THEN** zeigt die Uhr die Hauptseite der Erholung

#### Scenario: Große Schrift
- **GIVEN** die größte Bedienungshilfen-Schriftgröße auf der Uhr
- **WHEN** die Uhr „Satz bereit“ zeigt
- **THEN** lässt sich die Hauptseite scrollen, und Hauptwert und „Satz erledigt“ sind vollständig erreichbar, ohne abgeschnitten zu sein

#### Scenario: Leerlauf mit Start
- **GIVEN** auf dem iPhone läuft keine Einheit, und die Uhr zeichnet nichts auf
- **WHEN** die Uhr-App geöffnet wird
- **THEN** zeigt sie „Gainer“, „Draußen starten“ mit „Laufen“, „Gehen“, „Wandern“ und „Rad draußen“ und darunter „Geräte, Training und Ruhemessung startest du am iPhone.“, ohne Steuerseite

### Requirement: Outdoor-Aufzeichnung auf der Uhr

Tippt der Nutzer im Leerlauf eine Sportart an, MUST die Uhr sofort eine Workout-Sitzung draußen starten und Strecke, Puls und Energie selbst aufzeichnen, auch ohne erreichbares iPhone. Orte MUST sie mit den Grenzen der „GPS-Aufzeichnung“ am iPhone filtern. In der Pause MUST sie keine Punkte und keine Energie zählen. Den Standort MUST sie nur zwischen Start und Ende lesen („Beim Verwenden“). Ist er abgelehnt, eingeschränkt oder ungenau, MUST sie „Standort aus“ mit „Ohne Strecke starten“ zeigen.

#### Scenario: Lauf ohne iPhone
- **GIVEN** das iPhone ist nicht erreichbar, und der Standort ist freigegeben
- **WHEN** der Nutzer auf der Uhr „Laufen“ antippt
- **THEN** beginnt sofort eine Aufzeichnung mit laufender Dauer und Strecke

#### Scenario: Ungenauer Ort auf der Uhr
- **GIVEN** eine laufende Aufzeichnung auf der Uhr
- **WHEN** watchOS einen Ort mit 40 m Genauigkeit meldet
- **THEN** speichert die Uhr keinen Punkt

#### Scenario: Pause auf der Uhr
- **GIVEN** eine laufende Aufzeichnung auf der Uhr
- **WHEN** der Nutzer auf der Steuerseite „Pause“ tippt, 200 m geht und „Fortsetzen“ tippt
- **THEN** kommen in der Pause keine Punkte hinzu, und die 200 m zählen nicht zur Distanz

#### Scenario: Standort abgelehnt
- **GIVEN** der Nutzer hat den Standort für Gainer auf der Uhr abgelehnt
- **WHEN** er „Rad draußen“ antippt
- **THEN** zeigt die Uhr „Standort aus“ und „Ohne Strecke starten“, und dieser Knopf startet eine Aufzeichnung ohne Strecke

#### Scenario: iPhone-Einheit läuft
- **GIVEN** auf dem iPhone läuft eine Cardio-Einheit mit der Uhr als Quelle
- **WHEN** der Nutzer die Uhr-App öffnet
- **THEN** zeigt sie diese Einheit und keinen Start

### Requirement: Anzeige der Uhraufzeichnung

Während einer Aufzeichnung auf der Uhr SHALL die Hauptseite oben Sportart und GPS-Zustand (Schwellen wie „GPS-Zustand live“), groß die aktive Dauer, Distanz aus der Strecke, aktuelles Tempo und Ø (Rad km/h), unten Puls und kcal zeigen, ohne Karte und ohne Zonen. Ohne Ort oder Strecke MUST sie „–“ statt Distanz und Tempo zeigen. In der Pause MUST die Dauer stehen und „Fortsetzen“ die Hauptaktion sein. „iPhone nicht erreichbar“ MUST NOT erscheinen.

#### Scenario: Werte beim Laufen auf der Uhr
- **GIVEN** eine Aufzeichnung auf der Uhr mit 4,21 km, aktuell 5:12 pro km, Ø 5:20 pro km und 6 m Genauigkeit
- **WHEN** die Hauptseite aktualisiert
- **THEN** zeigt sie „4,21“ km, „5:12“, „Ø 5:20 /km“ und „GPS gut“, und VoiceOver liest „Tempo 5 Minuten 12 pro Kilometer“

#### Scenario: Rad auf der Uhr
- **GIVEN** eine Aufzeichnung „Rad draußen“ mit 28,4 km/h aktuell
- **WHEN** die Hauptseite aktualisiert
- **THEN** zeigt sie „28,4“ unter „km/h“ statt eines Tempos pro Kilometer

#### Scenario: GPS sucht auf der Uhr
- **GIVEN** eine Aufzeichnung auf der Uhr ohne bisherigen Ort
- **WHEN** die Hauptseite erscheint
- **THEN** läuft die Dauer, oben steht „GPS sucht …“, und Distanz und Tempo zeigen „–“

### Requirement: Ende auf der Uhr

„Beenden“ MUST eine Aufzeichnung auf der Uhr ab 60 s aktiver Dauer ohne Nachfrage auf der Uhr speichern; darunter MUST die Uhr „Speichern“ und „Verwerfen“ anbieten, und „Verwerfen“ löscht sie sofort. Nach dem Speichern SHALL die Uhr „Gespeichert auf der Uhr“ mit Distanz und Dauer zeigen und nach der Bestätigung des iPhones „Ans iPhone übergeben“. Start, Speichern und Verwerfen SHALL spürbar sein; Speichern wird angesagt.

#### Scenario: Beenden nach 24 Minuten ohne iPhone
- **GIVEN** eine Aufzeichnung auf der Uhr von 24 min, das iPhone ist nicht erreichbar
- **WHEN** der Nutzer „Beenden“ tippt
- **THEN** zeigt die Uhr „Gespeichert auf der Uhr“ und „Geht ans iPhone, sobald es erreichbar ist.“

#### Scenario: Kurze Aufzeichnung verwerfen
- **GIVEN** eine Aufzeichnung auf der Uhr von 30 s
- **WHEN** der Nutzer „Beenden“ und dann „Verwerfen“ tippt
- **THEN** ist die Aufzeichnung gelöscht, und der Leerlauf zeigt keine wartende Einheit

#### Scenario: Bestätigung kommt an
- **GIVEN** die Uhr zeigt „Gespeichert auf der Uhr“
- **WHEN** das iPhone die Einheit bestätigt
- **THEN** wechselt die Ansicht zu „Ans iPhone übergeben“

### Requirement: Übergabe der Uhraufzeichnung

Die Uhr MUST eine Aufzeichnung mindestens alle 10 s sichern und eine beendete übertragen, bis das iPhone sie mit ihrer ID bestätigt; erst dann löscht sie sie, ohne Zeitlimit. Scheitert eine Übertragung oder startet die App neu, MUST sie erneut senden. Endet die Sitzung ohne „Beenden“ (Akku, Absturz), MUST die Uhr die Aufzeichnung bis zur letzten Sicherung beenden und übergeben. Unbestätigte Einheiten SHALL der Leerlauf mit „1 Einheit wartet aufs iPhone“ zeigen.

#### Scenario: iPhone später erreichbar
- **GIVEN** eine beendete Aufzeichnung auf der Uhr, das iPhone war nicht erreichbar
- **WHEN** das iPhone wieder erreichbar ist und Gainer öffnet
- **THEN** erhält es die Einheit, bestätigt sie, und die Uhr löscht sie

#### Scenario: Akku leer
- **GIVEN** eine Aufzeichnung auf der Uhr, zuletzt nach 31:40 gesichert, dann ist der Akku leer
- **WHEN** die Uhr-App wieder startet
- **THEN** ist die Aufzeichnung mit 31:40 beendet und wartet aufs iPhone

#### Scenario: Zwei wartende Einheiten
- **GIVEN** zwei beendete, unbestätigte Aufzeichnungen
- **WHEN** die Uhr den Leerlauf zeigt
- **THEN** steht dort „2 Einheiten warten aufs iPhone“

### Requirement: Grenzen der Uhraufzeichnung

Endet eine Aufzeichnung auf der Uhr in einer Pause, MUST der Pausenbeginn als Ende gelten, wie am iPhone. Als Ende MUST die Uhr höchstens 24 h nach dem Start speichern. Ab 200 Pausen MUST sie „Pause“ nicht mehr anbieten. Eine kurze Aufzeichnung ohne Antwort auf „Speichern“ oder „Verwerfen“ MUST sie nach einem Neustart der App verwerfen, statt sie zu übergeben.

#### Scenario: Beenden in der Pause
- **GIVEN** eine Aufzeichnung auf der Uhr, pausiert seit 30:00
- **WHEN** der Nutzer bei 34:00 „Beenden“ tippt
- **THEN** endet die Einheit bei 30:00 ohne Pause am Ende

#### Scenario: 200 Pausen
- **GIVEN** eine Aufzeichnung auf der Uhr mit 200 abgeschlossenen Pausen
- **WHEN** der Nutzer die Steuerseite öffnet
- **THEN** fehlt „Pause“, und die Aufzeichnung läuft mit Puls und Energie weiter

#### Scenario: Kurze Einheit und Neustart
- **GIVEN** eine Aufzeichnung von 30 s, die Uhr fragt „Speichern“ oder „Verwerfen“
- **WHEN** die App vor einer Antwort endet und neu startet
- **THEN** ist die Aufzeichnung verworfen, und das iPhone erhält sie nicht

### Requirement: Uhraufzeichnung im iPhone

Das iPhone MUST eine übertragene Aufzeichnung auch im Hintergrund annehmen und beim Start, bei Rückkehr und nach Empfang mit angemeldetem Konto als Cardio-Einheit mit ihrer ID anlegen: wie eine iPhone-Aufzeichnung berechnet (Distanz, Splits, Höhe, Bestzeiten aus der Strecke; Puls je 5 s), ohne Quelle, Energie mit Herkunft „Apple Watch“. Danach MUST es sie bestätigen. Eine bekannte oder gelöschte ID MUST es nur bestätigen, eine unlesbare weder anlegen noch bestätigen.

#### Scenario: Lauf von der Uhr
- **GIVEN** eine übertragene Laufaufzeichnung über 5,3 km mit Strecke
- **WHEN** der Nutzer Gainer auf dem iPhone öffnet
- **THEN** zeigt das Tagebuch einen Lauf mit 5,3 km, Karte und Splits, und Apple Health erhält ihn mit Route vom iPhone

#### Scenario: Doppelte Zustellung
- **GIVEN** eine bereits angelegte Einheit von der Uhr
- **WHEN** dieselbe Datei erneut ankommt
- **THEN** entsteht keine zweite Einheit, und das iPhone bestätigt sie erneut

#### Scenario: Gelöschte Einheit von der Uhr
- **GIVEN** der Nutzer hat eine von der Uhr übernommene Einheit gelöscht
- **WHEN** dieselbe Datei erneut ankommt
- **THEN** kommt die Einheit nicht zurück

#### Scenario: Abgemeldet
- **GIVEN** in der iPhone-App ist niemand angemeldet
- **WHEN** eine Aufzeichnung ankommt
- **THEN** bleibt sie im Eingang, bis sich ein Konto anmeldet

### Requirement: Uhraufzeichnung und iPhone-Einheit

Startet das iPhone eine Einheit mit der Uhr als Quelle, während die Uhr selbst aufzeichnet, MUST die Aufzeichnung der Uhr unverändert weiterlaufen; das Ende einer iPhone-Einheit MUST sie nicht beenden. Die Uhr MUST auch bei eigener Aufzeichnung ihr Workout verwerfen, damit Apple Health die Einheit nur vom iPhone erhält.

#### Scenario: iPhone startet während der Aufzeichnung
- **GIVEN** die Uhr zeichnet einen Lauf auf
- **WHEN** der Nutzer auf dem iPhone eine Einheit mit der Uhr als Quelle startet und beendet
- **THEN** läuft die Aufzeichnung der Uhr weiter, und die iPhone-Einheit erhält keine Pulswerte der Uhr

#### Scenario: Kein Workout der Uhr in Apple Health
- **GIVEN** „Trainings automatisch sichern“ ist an, und eine auf der Uhr aufgezeichnete Einheit wurde vom iPhone übernommen
- **WHEN** der Nutzer Apple Health öffnet
- **THEN** gibt es dort genau ein Workout, das der Gainer-App auf dem iPhone

### Requirement: Start aus einem Cardio-Block

Ein Start aus einem Cardio-Block MUST das Start-Sheet mit Sportart, Zieldauer und Ziel des Blocks vorbelegen; alles bleibt änderbar. Ohne Ziel, ohne bekannte Pulszonen oder bei gelöschter Vorlage MUST der letzte Zielbereich gelten; die gelöschte Vorlage SHALL das Sheet nennen. Die Einheit MUST den Block dauerhaft tragen, sonst eine normale Einheit sein. Die Vorbelegung von „Cardio starten“ MUST NOT sich ändern. Nach dem Ende MUST die App dorthin zurückkehren, wo der Start war.

#### Scenario: Zone des Blocks
- **GIVEN** ein Block „Crosstrainer · 5 min“ mit Ziel „Zone 2“, Zone 2 ist 114–133 bpm, zuletzt genutzt wurde das Rad-Ergometer
- **WHEN** der Nutzer den Block startet
- **THEN** zeigt das Start-Sheet Crosstrainer, 5 min und 114–133 bpm
- **AND** das nächste „Cardio starten“ ist weiter mit Rad-Ergometer vorbelegt

#### Scenario: Gelöschte Vorlage
- **GIVEN** ein Block, dessen eigene Vorlage gelöscht wurde
- **WHEN** der Nutzer ihn startet
- **THEN** zeigt das Sheet „Freie Einheit“ und „Die Vorlage aus dem Plan gibt es nicht mehr.“, und der Start ist möglich

### Requirement: Hinweis bei Zieldauer

Hat eine Einheit eine Zieldauer und keine Vorlage, MUST beim Erreichen der aktiven Zieldauer genau eine Mitteilung „Zieldauer erreicht“ mit dem gewählten Timerton erscheinen, auch bei gesperrtem Display und ohne Pulsquelle. Die Einheit MUST weiterlaufen. Pausen MUST den Hinweis verschieben; nach Beenden oder Verwerfen MUST NOT er erscheinen. Mit Sprachansagen SHALL die App ihn zusätzlich ansagen. Die Live-Ansicht SHALL Zieldauer und Restzeit zeigen.

#### Scenario: Gesperrt ohne Gurt
- **GIVEN** eine Einheit mit Zieldauer 5 min ohne Gurt, das iPhone ist gesperrt
- **WHEN** 5 aktive Minuten vergangen sind
- **THEN** erscheint „Zieldauer erreicht“ mit Ton, und die Einheit läuft weiter

#### Scenario: Pause
- **GIVEN** eine Einheit mit Zieldauer 5 min, die nach 3 min für 2 min pausiert
- **WHEN** seit dem Start 5 min vergangen sind
- **THEN** erscheint kein Hinweis, sondern erst nach 7 min

#### Scenario: Vorher beendet
- **WHEN** der Nutzer die Einheit nach 4 min beendet
- **THEN** erscheint kein Hinweis

### Requirement: Blockbezug der Einheit im Sync

Eine Einheit SHALL optional den Cardio-Block, aus dem sie gestartet wurde, und den Cardio-Plan tragen, den sie erledigt hat. Beide MUST nach dem ersten Speichern fest sein; fehlen sie, MUST der Server den gespeicherten Wert behalten. Ein Verweis auf einen unbekannten Block oder Plan MUST NOT das Speichern verhindern und MUST NOT fremde Daten zugänglich machen.

#### Scenario: Ältere App ändert die Notiz
- **GIVEN** eine Einheit mit Blockbezug
- **WHEN** eine ältere App ihre Notiz ändert und den Bezug nicht sendet
- **THEN** bleibt der Bezug erhalten
