## MODIFIED Requirements

### Requirement: Puls im Trainingsscreen

Ein aktives Training SHALL im Kopf neben der Laufzeit den aktuellen Puls zeigen, solange die gewählte Pulsquelle (Apple Watch oder Gurt) als verbunden gilt, ein Gurt nur mit höchstens 10 s altem Wert, auch bei ausgeschalteter Aufzeichnung. Ohne Quelle MUST die Anzeige fehlen. Ist „Puls im Krafttraining aufzeichnen“ an, MUST die App den Puls über das ganze Training als 5-s-Reihe mit dem Namen der Quelle aufzeichnen und beim Beenden am Training speichern; ein verworfenes Training speichert nichts.

#### Scenario: Gurt verbunden
- **GIVEN** ein aktives Training und ein verbundener Gurt mit 128 bpm
- **WHEN** der Trainingsscreen offen ist
- **THEN** zeigt der Kopf neben der Laufzeit „128 bpm“

#### Scenario: Keine Quelle
- **GIVEN** ein aktives Training ohne gemerkte Pulsquelle
- **WHEN** der Trainingsscreen erscheint
- **THEN** zeigt der Kopf keinen Puls

#### Scenario: Uhr-Wert verzögert
- **GIVEN** ein aktives Training mit verbundener Apple Watch, deren letzter Wert 30 s alt am iPhone ankam
- **WHEN** der Trainingsscreen offen ist
- **THEN** zeigt der Kopf weiter diesen Puls, bis die Quelle nicht mehr als verbunden gilt

#### Scenario: Gurt ohne Messwert
- **GIVEN** ein aktives Training, der Gurt bleibt verbunden, sein letzter Wert ist 11 s alt
- **WHEN** der Trainingsscreen offen ist
- **THEN** zeigt der Kopf keinen Puls

#### Scenario: Aufzeichnung über Pausen und Hintergrund
- **GIVEN** die Aufzeichnung ist an, der Gurt „Polar H10“ ist verbunden und ein Training läuft 40 min
- **WHEN** der Nutzer zwischendurch 10 min eine andere App nutzt und danach das Training beendet
- **THEN** speichert das Training eine Reihe in 5-s-Werten vom Start bis zum Ende, auch für die 10 min im Hintergrund, und „Polar H10“ als Quelle

#### Scenario: Training verwerfen
- **GIVEN** die Aufzeichnung läuft in einem aktiven Training
- **WHEN** der Nutzer das Training verwirft
- **THEN** speichert die App keine Pulsreihe und beendet die Aufzeichnung

#### Scenario: Abmelden während eines Trainings
- **GIVEN** die App zeichnet in einem aktiven Training den Puls mit eigener Überwachung auf
- **WHEN** der Nutzer sich abmeldet oder das Konto wechselt
- **THEN** sichert die App den Entwurf des Kontos und beendet die Überwachung; meldet sich dasselbe Konto wieder an, zeichnet sie weiter auf, und die Werte dazwischen fehlen

#### Scenario: Gleichzeitige Cardio-Einheit
- **GIVEN** eine Cardio-Einheit misst mit dem Gurt den Puls, und der Nutzer startet ein Krafttraining
- **WHEN** beide laufen
- **THEN** zeichnet das Krafttraining dieselben Werte auf, ohne die Messung der Cardio-Einheit zu stören

### Requirement: Satz von der Uhr abhaken

„Satz erledigt“ auf der Uhr MUST den nächsten offenen Satz auf dem iPhone abhaken wie ein Tipp auf seinen Satzstatus (Vorwerte in die leeren Felder) und dabei wie auf dem iPhone die Satzzeit setzen. Die Uhr MUST den Knopf nur anbieten, wenn das den Satz vollständig macht. Befehle für ein anderes Training oder einen anderen Satz MUST verworfen werden.

#### Scenario: Satz von der Uhr abhaken
- **GIVEN** ein aktives Training, nächster offener Satz „Bankdrücken Satz 2 von 4“ mit Vorwert 80 kg × 8
- **WHEN** der Nutzer auf der Uhr „Satz erledigt“ tippt
- **THEN** steht auf dem iPhone 80 kg × 8 in Satz 2, der Satz gilt als erfasst, und die Uhr zeigt Satz 3

#### Scenario: Kein Vorwert
- **GIVEN** der nächste offene Satz hat keinen Vorwert
- **WHEN** die Uhr den Satz zeigt
- **THEN** ist „Satz erledigt“ nicht verfügbar und die Uhr sagt, dass die Werte am iPhone eingetragen werden

#### Scenario: Satzzeit von der Uhr
- **GIVEN** ein aktives Training, nächster offener Satz mit Vorwert, die Puls-Aufzeichnung ist aus
- **WHEN** der Nutzer um 18:05:30 auf der Uhr „Satz erledigt“ tippt
- **THEN** trägt der Satz 18:05:30 als Satzzeit

## ADDED Requirements

### Requirement: Satzzeit beim Abhaken

Wird ein Satz in einem aktiven Training vollständig, ob auf dem iPhone oder von der Uhr, MUST die App den Zeitpunkt als Satzzeit am Satz speichern, unabhängig von der Puls-Aufzeichnung. Wird der Satz wieder unvollständig, MUST die Satzzeit leer werden. Sätze früherer Trainings, in beendeten Trainings erfasste, beim Beenden mit Vorwerten gefüllte und vom KI-Assistenten angelegte Sätze MUST ohne Satzzeit bleiben; Änderungen durch den Assistenten MUST vorhandene Satzzeiten behalten.

#### Scenario: Satz im aktiven Training erfassen
- **GIVEN** ein aktives Training mit offenem Satz 1 von Bankdrücken
- **WHEN** der Nutzer um 18:02:10 die Wiederholungen einträgt und der Satz vollständig wird
- **THEN** trägt Satz 1 18:02:10 als Satzzeit

#### Scenario: Satz zurücknehmen
- **GIVEN** ein erfasster Satz mit Satzzeit
- **WHEN** der Nutzer ihn wieder öffnet
- **THEN** hat der Satz keine Satzzeit mehr

#### Scenario: Beendetes Training nachtragen
- **GIVEN** ein beendetes Training mit offenem Satz 3
- **WHEN** der Nutzer Satz 3 nachträglich vervollständigt
- **THEN** bleibt Satz 3 ohne Satzzeit

#### Scenario: Assistent ändert ein Training
- **GIVEN** ein beendetes Training, dessen Satz 1 eine Satzzeit trägt
- **WHEN** der Assistent die Wiederholungen von Satz 1 ändert und einen Satz 4 anlegt
- **THEN** behält Satz 1 seine Satzzeit und Satz 4 hat keine

### Requirement: Puls je Satz auswerten

Für ein Training mit Pulsreihe MUST die App Ø-, Max-Puls und Ø-Erholung und je Satz mit Satzzeit t Start (Minimum von max(t−120 s, vorige Satzzeit+15 s) bis t−10 s), Spitze (Maximum von t−30 s bis t+15 s), Anstieg und Erholung (Spitze minus Wert bei t+60 s) zeigen, je Übung die Mittelwerte. Liegt die nächste Satzzeit vor t+60 s, MUST „zu kurze Pause“ statt der Erholung stehen. Fehlt ein Wert, entfällt nur er; ohne Pulsreihe fehlt alles.

#### Scenario: Satzwerte
- **GIVEN** ein beendetes Training mit Pulsreihe; vor Satz 1 von Bankdrücken lag der Puls bei 98, beim Abhaken stieg er auf 148, 60 s danach lag er bei 115, der nächste Satz folgte nach 90 s
- **WHEN** der Nutzer das Training öffnet
- **THEN** zeigt die Satzzeile „♥ 98→148 · +50 · −33“

#### Scenario: Zu kurze Pause
- **GIVEN** wie oben, der nächste Satz wurde aber 59 s nach Satz 1 abgehakt
- **WHEN** der Nutzer das Training öffnet
- **THEN** zeigt die Satzzeile „♥ 98→148 · +50 · zu kurze Pause“
- **AND** bei genau 60 s Abstand zeigt sie die Erholung

#### Scenario: Abschnitt Puls
- **GIVEN** ein beendetes Training mit Pulsreihe der Apple Watch und zwei Übungen
- **WHEN** der Nutzer das Training öffnet
- **THEN** zeigt der Abschnitt „Puls“ die Kurve mit einem Strich je abgehaktem Satz und einem Balken je Übung, „Ø-Puls“, „Max-Puls“, „Ø-Erholung“ und „Gemessen mit Apple Watch · 5-s-Werte“

#### Scenario: Kurzzeile je Übung
- **GIVEN** Bankdrücken hat drei Sätze mit Pulswerten
- **WHEN** der Nutzer das Training öffnet
- **THEN** steht unter dem Übungsnamen „Ø Start … · Ø Spitze … · Ø Anstieg +… · Ø Erholung −…“ mit den Mittelwerten der Sätze, die den jeweiligen Wert haben

#### Scenario: Satz am Trainingsbeginn
- **GIVEN** Satz 1 wurde 5 s nach Trainingsbeginn abgehakt
- **WHEN** der Nutzer das Training öffnet
- **THEN** zeigt die Satzzeile Spitze und Erholung, aber keinen Start und keinen Anstieg

#### Scenario: Ohne Pulsreihe
- **GIVEN** ein Training ohne Pulsreihe, dessen Sätze Satzzeiten tragen
- **WHEN** der Nutzer das Training öffnet
- **THEN** zeigt die App keinen Abschnitt „Puls“, keine Kurzzeilen und keine Pulsangaben in den Sätzen

#### Scenario: Große Schrift
- **GIVEN** Textgröße 2,0 und ein Training mit Pulswerten
- **WHEN** der Nutzer das Training öffnet
- **THEN** steht die Pulsangabe in einer eigenen Zeile unter Gewicht × Wiederholungen, die Kurzzeile bricht um, und nichts läuft über

#### Scenario: VoiceOver
- **GIVEN** VoiceOver ist an
- **WHEN** der Fokus auf einen Satz mit Pulswerten fällt
- **THEN** liest VoiceOver „Startpuls 98, Spitze 148, Anstieg 50, Erholung 33“ und die Kurve nicht

### Requirement: Pulsreihe folgt dem geänderten Start

Ändert der Nutzer den Start eines Trainings mit Pulsreihe, MUST jeder Wert der Reihe seine Uhrzeit behalten, auf ganze 5-s-Intervalle genau: Ein früherer Start stellt leere Werte voran, ein späterer lässt die ersten Werte fallen.

#### Scenario: Start nachträglich ändern
- **GIVEN** ein beendetes Training von 18:00 mit Pulsreihe, Satz 1 um 18:30 mit Spitze 148
- **WHEN** der Nutzer den Start auf 17:50 setzt
- **THEN** zeigt Satz 1 weiter die Spitze 148, und die Reihe beginnt mit 10 min ohne Werte

### Requirement: Puls im Krafttraining abschaltbar

Die Cardio-Einstellungen MUST im Abschnitt „Puls“ den Schalter „Puls im Krafttraining aufzeichnen“ zeigen, je Konto auf dem Gerät gespeichert und ohne frühere Wahl an. Aus MUST die App keinen Puls am Training speichern; Live-Puls und Satzzeiten bleiben. Ausschalten während eines Trainings MUST die laufende Reihe verwerfen; Einschalten MUST ab diesem Zeitpunkt aufzeichnen, die Werte davor bleiben leer.

#### Scenario: Ohne frühere Wahl
- **GIVEN** ein Konto, das den Schalter nie geändert hat
- **WHEN** der Nutzer die Cardio-Einstellungen öffnet
- **THEN** ist „Puls im Krafttraining aufzeichnen“ an, darunter steht „Aus: Der Puls erscheint weiter live im Trainingskopf, gespeichert wird nichts, und Satzzeiten bleiben erhalten.“

#### Scenario: Aus
- **GIVEN** der Schalter ist aus und ein Gurt ist verbunden
- **WHEN** der Nutzer ein Training mit Sätzen beendet
- **THEN** zeigt der Kopf während des Trainings den Puls, das Training speichert keine Pulsreihe, und die Sätze tragen ihre Satzzeiten

#### Scenario: Während des Trainings ausschalten
- **GIVEN** die Aufzeichnung läuft seit 20 min
- **WHEN** der Nutzer den Schalter ausschaltet und das Training später beendet
- **THEN** speichert das Training keine Pulsreihe

#### Scenario: Während des Trainings einschalten
- **GIVEN** ein Training läuft seit 10 min mit ausgeschaltetem Schalter und verbundenem Gurt
- **WHEN** der Nutzer den Schalter einschaltet und das Training nach weiteren 30 min beendet
- **THEN** enthält die Reihe Werte für die letzten 30 min, die ersten 10 min sind leer
