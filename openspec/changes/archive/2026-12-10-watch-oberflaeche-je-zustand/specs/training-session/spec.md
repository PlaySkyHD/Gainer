## MODIFIED Requirements

### Requirement: Apple Watch im Krafttraining

Ist die Uhr als Pulsquelle gemerkt, MUST die Gainer-Watch-App beim Start eines Krafttrainings automatisch starten. Ihre Hauptseite SHALL je Zustand die Hauptinfo groß zeigen: Satz bereit (Übung, Satzpunkte, „Satz n/m“ bzw. „Aufwärmen“, Ziel), Pause (Restzeit, nächster Satz oder nächste Übung), „Alle Sätze erledigt“ oder „Noch keine Übung“. „Training beenden“ MUST auf der Steuerseite stehen. Ihre Sitzung misst zusätzlich aktive Energie für das iPhone.

#### Scenario: Training mit Uhr
- **GIVEN** die Uhr ist als Pulsquelle gemerkt
- **WHEN** der Nutzer auf dem iPhone ein Training startet und Bankdrücken mit drei Sätzen und Vorwert 80 kg × 8 einträgt
- **THEN** zeigt die Hauptseite der Uhr „Bankdrücken“, drei Satzpunkte mit dem ersten umrandet, „Satz 1/3“ und groß „Ziel 80 kg × 8“ mit „Satz erledigt“, nach „Pause starten“ groß den Countdown mit „Nächster Satz 80 kg × 8“, und das iPhone erhält ihre Energie

#### Scenario: Satzpunkte nach Abhaken am iPhone
- **GIVEN** ein aktives Training mit Bankdrücken, vier Sätzen, davon zwei erfasst
- **WHEN** der Nutzer am iPhone Satz 3 abhakt
- **THEN** zeigt die Uhr drei gefüllte Punkte, den vierten umrandet und „Satz 4/4“, und VoiceOver liest „Satz 4 von 4, 3 erledigt“

#### Scenario: Aufwärmsatz
- **GIVEN** der nächste offene Satz ist ein Aufwärmsatz
- **WHEN** die Uhr ihn zeigt
- **THEN** steht unter den Satzpunkten „Aufwärmen“ statt „Satz n/m“

#### Scenario: Nächste Übung in der Pause
- **GIVEN** der zuletzt erledigte Satz gehört zu Bankdrücken, der nächste offene Satz zu Kniebeuge mit Vorwert 100 kg × 5, und der Pausentimer läuft
- **WHEN** die Uhr die Pause zeigt
- **THEN** steht unter der Restzeit „Nächste Übung“ mit „Kniebeuge“ und „100 kg × 5“ statt „Nächster Satz“

#### Scenario: Alle Sätze erledigt
- **GIVEN** ein aktives Training, alle Sätze erfasst, kein Pausentimer läuft
- **WHEN** die Uhr den Zustand zeigt
- **THEN** steht groß „Alle Sätze erledigt“ mit der Dauer, und die Hauptaktion ist „Training beenden“

#### Scenario: Noch keine Übung
- **GIVEN** ein aktives Training ohne einen einzigen Satz
- **WHEN** die Uhr den Zustand zeigt
- **THEN** steht „Noch keine Übung“ mit dem Hinweis „Übung am iPhone hinzufügen“ und ohne Hauptaktion

### Requirement: Training von der Uhr beenden

„Training beenden“ auf der Steuerseite der Uhr, bei allen erledigten Sätzen auch als Hauptaktion, MUST das Training wie „Beenden“ in der App beenden: mit Fehlwerten zeigt das iPhone den Fehlwerte-Dialog, sonst endet es direkt. Ist der Trainingsscreen offen, MUST das iPhone ihn erst nach vorn holen und dann im Screen fragen bzw. beenden. Schließt sich der Dialog ohne Wahl, MUST er beim nächsten Öffnen des Screens wieder erscheinen; „Weitertrainieren“ verwirft das Beenden.

#### Scenario: Beenden mit Fehlwerten
- **GIVEN** ein aktives Training mit zwei Sätzen ohne Werte
- **WHEN** der Nutzer auf der Steuerseite der Uhr „Training beenden“ tippt
- **THEN** öffnet das iPhone das Training und zeigt den Dialog „Training beenden?“

#### Scenario: Beenden ohne Fehlwerte
- **GIVEN** ein aktives Training, alle Sätze erfasst, Trainingsscreen geschlossen
- **WHEN** der Nutzer auf der Hauptseite der Uhr „Training beenden“ tippt
- **THEN** ist das Training beendet und erscheint im Tagebuch

#### Scenario: Beenden mit offenem Trainingsscreen
- **GIVEN** ein aktives Training mit einem Satz ohne Werte, Trainingsscreen offen
- **WHEN** der Nutzer auf der Uhr „Training beenden“ tippt
- **THEN** bleibt der Dialog „Training beenden?“ im Screen stehen, und „Ohne Werte beenden“ beendet das Training

#### Scenario: Rückkehr aus dem Hintergrund
- **GIVEN** die App ist im Hintergrund, der Trainingsscreen offen und ein Satz ohne Werte
- **WHEN** der Nutzer auf der Uhr „Training beenden“ tippt und die App danach über die Live Activity öffnet
- **THEN** zeigt der Trainingsscreen den Dialog „Training beenden?“

## ADDED Requirements

### Requirement: Pause von der Uhr anpassen

Läuft oder steht der Pausentimer des aktiven Trainings und folgt noch ein offener Satz, SHALL die Uhr „−15 s“ und „+15 s“ auf der Hauptseite und „Pause beenden“ auf der Steuerseite anbieten; „Satz erledigt“ erscheint erst nach der Pause. Die Befehle MUST wie die Tasten des Pausentimers am iPhone wirken und Befehle mit fremder Session-ID oder ohne laufenden bzw. stehenden Timer verwerfen. Ohne erreichbares iPhone MUST alle drei deaktiviert sein.

#### Scenario: Pause verlängern
- **GIVEN** ein aktives Training, der Pausentimer läuft mit 1:00 Restzeit
- **WHEN** der Nutzer auf der Uhr „+15 s“ tippt
- **THEN** zeigen iPhone und Uhr 1:15 Restzeit

#### Scenario: Pause beenden
- **GIVEN** ein aktives Training, der Pausentimer läuft, nächster offener Satz mit Vorwert
- **WHEN** der Nutzer auf der Steuerseite der Uhr „Pause beenden“ tippt
- **THEN** ist der Timer am iPhone beendet wie nach ✕, und die Uhr zeigt die Hauptseite mit „Satz erledigt“

#### Scenario: Angehaltener Timer
- **GIVEN** der Pausentimer steht am iPhone mit 0:45 Restzeit
- **WHEN** die Uhr die Pause zeigt
- **THEN** steht 0:45 in Sekundärfarbe mit „Angehalten“, und „−15 s“ setzt die Restzeit auf 0:30

#### Scenario: Pausentimer nach dem letzten Satz
- **GIVEN** „Timer automatisch starten“ ist an
- **WHEN** der Nutzer am iPhone den letzten offenen Satz erfasst und der Pausentimer startet
- **THEN** zeigt die Uhr „Alle Sätze erledigt“ mit „Training beenden“, ohne Restzeit und ohne „−15 s“ und „+15 s“

#### Scenario: Befehl für ein anderes Training
- **GIVEN** die Uhr sendet „+15 s“ mit der Session-ID eines beendeten Trainings
- **WHEN** das iPhone den Befehl empfängt
- **THEN** bleibt der Pausentimer des aktiven Trainings unverändert

#### Scenario: Ungültige Verschiebung
- **GIVEN** ein aktives Training mit laufendem Pausentimer
- **WHEN** das iPhone einen Befehl `adjustRest` mit 60 s statt ±15 s empfängt
- **THEN** verwirft es den Befehl, und die Restzeit bleibt unverändert

### Requirement: Fußzeile der Uhr im Krafttraining

Die Hauptseite der Uhr SHALL im Krafttraining unten den Puls und die vom iPhone nach der Zählregel gezählte Uhrenergie zeigen; ohne Uhrenergie MUST nur der Puls stehen, nie eine Schätzung. Das iPhone MUST die Energie auf ganze kcal gerundet und höchstens alle 10 s neu an die Uhr senden.

#### Scenario: Puls und Energie
- **GIVEN** ein aktives Training mit Puls 128 und gezählten 164 kcal der Uhr
- **WHEN** die Uhr die Hauptseite zeigt
- **THEN** steht unten „128“ und „164 kcal“, und VoiceOver liest „Puls 128, 164 Kilokalorien“

#### Scenario: Ohne Uhrenergie
- **GIVEN** ein aktives Training, die Uhr hat keine Energie geliefert, und die App schätzt den Verbrauch
- **WHEN** die Uhr die Hauptseite zeigt
- **THEN** steht unten nur der Puls

#### Scenario: Drosselung
- **GIVEN** die Uhr hat vor 4 s „164 kcal“ erhalten
- **WHEN** die gezählte Energie auf 166 kcal steigt
- **THEN** sendet das iPhone den neuen Wert erst 10 s nach dem vorigen
