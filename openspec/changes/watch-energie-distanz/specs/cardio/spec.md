## ADDED Requirements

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

Liegt Uhrenergie vor, MUST die Live-Ansicht unter Dauer, Ø-Puls und Max-Puls „Energie N kcal“ und bei Uhrdistanz über 0 „Distanz X km“ ohne „≈“ zeigen, mit der Fußnote „Energie und Distanz misst die Apple Watch; Pausen zählen nicht mit.“ Ohne Uhrdistanz MUST nur deren Zeile fehlen. In der Pause und ohne erreichbare Uhr MUST der letzte Wert stehen bleiben. Bis Textgröße 2,0 MUST nichts überlaufen; ab 1,5 stehen Beschriftung und Wert untereinander.

#### Scenario: Laufen mit Uhr
- **GIVEN** eine laufende Einheit „Laufen“ mit gezählten 212 kcal und 3 420 m der Uhr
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

## MODIFIED Requirements

### Requirement: Watch-App während Cardio

Startet auf dem iPhone eine Cardio-Einheit mit der Uhr als Quelle, MUST die Gainer-Watch-App automatisch starten und eine Workout-Sitzung mit Live-Puls führen. Die Uhr SHALL Puls, Zone und aktive Dauer der laufenden Einheit zeigen und „Pause“ bzw. „Fortsetzen“ sowie „Beenden“ anbieten; ihre Sitzung misst zusätzlich aktive Energie und je nach Sportart Distanz für das iPhone. Starten nur auf der Uhr MUST NOT möglich sein. Während der Erholungsmessung MUST die Uhr weiter Puls liefern.

#### Scenario: Start auf dem iPhone
- **GIVEN** die Uhr ist als Quelle gemerkt
- **WHEN** der Nutzer auf dem iPhone eine Einheit „Laufen“ startet
- **THEN** startet die Watch-App, zeigt Puls, Zone und Dauer, und das iPhone erhält ihre Pulswerte sowie Energie und Distanz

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
