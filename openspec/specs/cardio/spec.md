# cardio Specification

## Purpose
Cardio-Einheiten auf Rad-Ergometer, Laufband, Rudergerät und weiteren Geräten mit Bluetooth-Pulsgurt: Zielbereich und Zonenalarm, Intervall-Vorlagen, Sprachansagen, Live Activity, Kennzahlen, HRV, Wochenstatistik und Export nach Apple Health.

## Requirements

### Requirement: Cardio-Einheit starten und beenden

Der Nutzer SHALL im Trainings-Tab eine Cardio-Einheit starten können, unabhängig von Trainingsplänen und einem aktiven Krafttraining. Das Start-Sheet MUST eine Zeile „Gerät“ zeigen, vorbelegt mit der zuletzt genutzten Sportart (lokal, Standard Rad-Ergometer); Vorlagen bleiben geräteunabhängig. Es MUST höchstens eine laufende Einheit geben. Beim Beenden MUST sie mit Sportart, Start, Ende, Zielbereich, Pulsreihe und RR-Intervallen gespeichert werden.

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
- **GIVEN** eine Einheit, die seit 40 s läuft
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

Der Nutzer SHALL einen Zielbereich von–bis in bpm (40–230, von < bis) vor und während der Einheit festlegen können. Liegt der Puls nach der Aufwärmzeit länger als 15 s außerhalb, MUST eine Benachrichtigung mit Ton erscheinen, auch bei gesperrtem Display. Bleibt der Puls außerhalb, MUST sie sich höchstens alle 60 s wiederholen.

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
- **WHEN** der Puls in der zweiten Minute bei 100 liegt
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

Cardio-Einheiten SHALL im Trainings-Tagebuch und im Kalender im passenden Monat erscheinen, erkennbar an Label und Symbol ihrer Sportart und mit Dauer, Ø-Puls und Anteil im Zielbereich. Die Detailansicht MUST Label und Symbol der Sportart, die Pulskurve mit Zielband, die Kennzahlen und die manuell änderbaren Werte (Distanz, kcal, Notiz und bei Arten mit Leistung die Ø-Leistung) zeigen. Bei Arten ohne Leistung DARF die App keine Ø-Leistung anbieten. Löschen MUST bestätigt werden.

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

Nach dem Beenden einer Einheit mit Pulssignal SHALL die App 60 s weiter messen und den Pulsabfall speichern. Die Dauer der Einheit MUST beim Beenden enden. Die Erholung MUST überspringbar sein.

#### Scenario: Erholung gemessen
- **GIVEN** Ø-Puls 152 in den letzten 10 s vor dem Beenden
- **WHEN** der Puls 60 s später bei 124 liegt
- **THEN** zeigt die Detailansicht „Erholung −28 bpm in 1 min“

#### Scenario: Übersprungen
- **GIVEN** die Erholungsanzeige läuft
- **WHEN** der Nutzer „Überspringen“ tippt
- **THEN** ist die Einheit ohne Erholungswerte gespeichert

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

Nach dem Beenden eines aktiven Krafttrainings SHALL die Zusammenfassung „Cardio anhängen“ anbieten, sofern die Einstellung an ist und keine Cardio-Einheit läuft. Ein Tipp auf „Starten“ MUST mit dem gemerkten Gurt, der zuletzt genutzten Sportart und der zuletzt genutzten Vorlage bzw. dem letzten Zielbereich starten.

#### Scenario: Push beendet
- **GIVEN** das Krafttraining „Push“ läuft, zuletzt wurde „Zone 2 – 30 min“ auf dem Rudergerät genutzt
- **WHEN** der Nutzer „Push“ beendet und in der Zusammenfassung „Starten“ tippt
- **THEN** läuft eine Einheit auf dem Rudergerät mit „Zone 2 – 30 min“ und die Live-Ansicht ist offen

#### Scenario: Ausgeschaltet
- **GIVEN** „Cardio nach Krafttraining anbieten“ ist aus
- **WHEN** der Nutzer ein Krafttraining beendet
- **THEN** zeigt die Zusammenfassung keine Cardio-Karte

### Requirement: Intervall-Vorlagen

Der Nutzer SHALL Vorlagen aus Phasen mit Dauer und Zielbereich (Zone oder bpm) wählen, anlegen, ändern und löschen können. Während einer Einheit mit Vorlage MUST der Zielbereich zu Phasenbeginn wechseln, und der Wechsel MUST angekündigt werden, auch bei gesperrtem Display.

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

### Requirement: Phasen in der gespeicherten Einheit

Eine Einheit mit Vorlage SHALL Vorlagenname und aufgelöste Phasen speichern. Die Zeit im Zielbereich MUST gegen die jeweils gültige Phase gerechnet werden. Die Pulskurve MUST das Zielband stufenweise je Phase zeigen.

#### Scenario: Zeit im Ziel je Phase
- **GIVEN** Phase 1 (0–5 s, Ziel 110–130) und Phase 2 (5–10 s, Ziel 150–170), Intervall 5 s, Werte 120 und 160
- **WHEN** die Kennzahlen berechnet werden
- **THEN** ist die Zeit im Zielbereich 10 s

### Requirement: Sprachansagen

Sind Sprachansagen eingeschaltet, SHALL die App Zonenalarme, Phasenwechsel und im gewählten Intervall Dauer und Puls auf Deutsch ansagen und andere Audiowiedergabe währenddessen leiser stellen. Standardmäßig MUST die Funktion aus sein.

#### Scenario: Musik läuft
- **GIVEN** Sprachansagen an und Musik läuft
- **WHEN** der Puls 16 s über dem Ziel liegt
- **THEN** wird die Musik leiser, die App sagt „Puls 146, über dem Ziel. Etwas langsamer.“ und die Musik wird wieder lauter

#### Scenario: Intervallansage
- **GIVEN** Sprachansagen alle 5 Minuten
- **WHEN** 10 Minuten vergangen sind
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

Eine Cardio-Einheit SHALL genau eine Sportart haben. Erlaubt MUST genau diese Wire-Namen sein:

| Wire | Label | Leistung | Indoor |
|---|---|---|---|
| `IndoorCycling` | Rad-Ergometer | ja | ja |
| `Running` | Laufen | nein | nein |
| `Walking` | Gehen | nein | nein |
| `Rowing` | Rudergerät | ja | ja |
| `Elliptical` | Crosstrainer | nein | ja |
| `SkiErgometer` | Ski-Ergometer | ja | ja |
| `StairStepper` | Stepper | nein | ja |

Gespeicherte Rad-Ergometer-Einheiten MUST unverändert bleiben.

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

Nach der Freigabe MUST die App bei Start und Rückkehr neue Workouts aus Apple Health als Cardio-Einheiten mit `source` `healthKit` und Quellname anlegen: Laufen, Gehen, Indoor-Rad, Rudern, Crosstrainer (`Elliptical`), Stepper, Indoor-Skilanglauf (`SkiErgometer`), mit Distanz, aktiver Energie und Puls. Andere Sportarten MUST übersprungen werden. Importierte Einheiten MUST NOT nach Apple Health exportiert werden und zählen im Aktivitätsvorschlag wie aufgezeichnete.

#### Scenario: Krafttraining der Uhr
- **GIVEN** ein Krafttraining-Workout der Uhr in Apple Health
- **WHEN** die App importiert
- **THEN** entsteht keine Cardio-Einheit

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

Mit „Trainings automatisch sichern“ (standardmäßig an) MUST die App eigene beendete Cardio-Einheiten nach dem Speichern ohne Nutzeraktion exportieren, geänderte Export-Inhalte mit höherer Version ersetzen, ohne Puls, Distanz oder Energie doppelt zu hinterlassen, und gelöschte exportierte Einheiten in Apple Health löschen. Aus Apple Health importierte Einheiten MUST NOT exportiert werden. Fehler DÜRFEN Beenden und Speichern nicht abbrechen.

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

Startet auf dem iPhone eine Cardio-Einheit mit der Uhr als Quelle, MUST die Gainer-Watch-App automatisch starten und eine Workout-Sitzung mit Live-Puls führen. Die Uhr SHALL Puls, Zone und Dauer der laufenden Einheit zeigen und „Beenden“ anbieten; Pause und Distanz gibt es nicht. Starten nur auf der Uhr MUST NOT möglich sein. Während der Erholungsmessung MUST die Uhr weiter Puls liefern.

#### Scenario: Start auf dem iPhone
- **GIVEN** die Uhr ist als Quelle gemerkt
- **WHEN** der Nutzer auf dem iPhone eine Einheit „Laufen“ startet
- **THEN** startet die Watch-App, zeigt Puls, Zone und Dauer, und das iPhone erhält ihre Pulswerte

### Requirement: Beenden von der Uhr

„Beenden“ von der Uhr MUST eine Cardio-Einheit ab 60 s Dauer ohne Nachfrage speichern; unter 60 s MUST das iPhone seine übliche Frage (verwerfen oder speichern) zeigen. Befehle mit der Session-ID einer anderen Einheit MUST verworfen werden.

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

Ist das iPhone nicht erreichbar und läuft auf der Uhr eine Workout-Sitzung, SHALL die Uhr „Auf der Uhr beenden“ anbieten. Es MUST nur die Sitzung der Uhr beenden und ihr Workout verwerfen; Einheit, Training oder Messung auf dem iPhone MUST unverändert bleiben. Ist das iPhone erreichbar, MUST die Uhr diese Aktion nicht zeigen.

#### Scenario: iPhone nicht erreichbar
- **GIVEN** eine laufende Einheit mit der Uhr als Quelle, und das iPhone ist nicht erreichbar
- **WHEN** der Nutzer auf der Uhr „Auf der Uhr beenden“ tippt
- **THEN** endet die Workout-Sitzung der Uhr ohne Workout in Apple Health, und die Einheit auf dem iPhone läuft weiter

#### Scenario: iPhone erreichbar
- **GIVEN** eine laufende Einheit mit der Uhr als Quelle, und das iPhone ist erreichbar
- **WHEN** die Uhr die Einheit zeigt
- **THEN** bietet sie nur „Beenden“ an, nicht „Auf der Uhr beenden“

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

Mit der Uhr als Quelle SHALL die HRV-Messung in Ruhe möglich sein. Der Ruhepuls MUST der Median der Live-Werte im Messfenster sein. Als HRV MUST die App den jüngsten Wert `heartRateVariabilitySDNN` aus Apple Health der letzten 24 h übernehmen und die Leseberechtigung beim Start der Messung anfragen. Gespeichert wird im bestehenden HRV-Feld des Check-ins.

#### Scenario: SDNN vorhanden
- **GIVEN** die Uhr als Quelle und in Apple Health ein SDNN-Wert von 48 ms von heute früh
- **WHEN** der Nutzer eine Messung mit Ruhepuls-Median 56 abschließt und speichert
- **THEN** enthält der Check-in Ruhepuls 56 und HRV 48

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
