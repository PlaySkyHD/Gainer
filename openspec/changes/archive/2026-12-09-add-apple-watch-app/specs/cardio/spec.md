## ADDED Requirements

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
