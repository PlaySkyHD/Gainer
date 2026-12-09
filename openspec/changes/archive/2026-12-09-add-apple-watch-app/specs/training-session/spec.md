## ADDED Requirements

### Requirement: Puls im Trainingsscreen

Ein aktives Training SHALL im Kopf neben der Laufzeit den aktuellen Puls zeigen, solange eine Pulsquelle (Apple Watch oder Gurt) verbunden ist und der Wert höchstens 10 s alt ist. Ohne verbundene Quelle MUST die Anzeige fehlen. Pulswerte MUST NOT am Training gespeichert werden.

#### Scenario: Gurt verbunden
- **GIVEN** ein aktives Training und ein verbundener Gurt mit 128 bpm
- **WHEN** der Trainingsscreen offen ist
- **THEN** zeigt der Kopf neben der Laufzeit „128 bpm“

#### Scenario: Keine Quelle
- **GIVEN** ein aktives Training ohne gemerkte Pulsquelle
- **WHEN** der Trainingsscreen erscheint
- **THEN** zeigt der Kopf keinen Puls

### Requirement: Apple Watch im Krafttraining

Ist die Uhr als Pulsquelle gemerkt, MUST die Gainer-Watch-App beim Start eines Krafttrainings automatisch starten. Die Uhr SHALL Puls, aktuelle Übung mit Satzposition, Zielwert, den Countdown des Pausentimers und „Beenden“ zeigen.

#### Scenario: Training mit Uhr
- **GIVEN** die Uhr ist als Pulsquelle gemerkt
- **WHEN** der Nutzer auf dem iPhone ein Training startet und Bankdrücken einträgt
- **THEN** zeigt die Uhr Puls, „Bankdrücken“, „Satz 1 von 3“ und nach „Pause starten“ den Countdown

### Requirement: Satz von der Uhr abhaken

„Satz erledigt“ auf der Uhr MUST den nächsten offenen Satz auf dem iPhone abhaken wie ein Tipp auf seinen Satzstatus (Vorwerte in die leeren Felder). Die Uhr MUST den Knopf nur anbieten, wenn das den Satz vollständig macht. Befehle für ein anderes Training oder einen anderen Satz MUST verworfen werden.

#### Scenario: Satz von der Uhr abhaken
- **GIVEN** ein aktives Training, nächster offener Satz „Bankdrücken Satz 2 von 4“ mit Vorwert 80 kg × 8
- **WHEN** der Nutzer auf der Uhr „Satz erledigt“ tippt
- **THEN** steht auf dem iPhone 80 kg × 8 in Satz 2, der Satz gilt als erfasst, und die Uhr zeigt Satz 3

#### Scenario: Kein Vorwert
- **GIVEN** der nächste offene Satz hat keinen Vorwert
- **WHEN** die Uhr den Satz zeigt
- **THEN** ist „Satz erledigt“ nicht verfügbar und die Uhr sagt, dass die Werte am iPhone eingetragen werden

### Requirement: Training von der Uhr beenden

„Beenden“ auf der Uhr MUST das Training wie „Beenden“ in der App beenden: mit Fehlwerten zeigt das iPhone den Fehlwerte-Dialog, sonst endet das Training direkt. Ist der Trainingsscreen offen, MUST das iPhone ihn erst nach vorn holen und dann im Screen fragen bzw. beenden. Schließt sich der Dialog ohne Wahl (etwa weil eine Live Activity das Training nach vorn holt), MUST er beim nächsten Öffnen des Screens wieder erscheinen; „Weitertrainieren“ verwirft das Beenden.

#### Scenario: Beenden mit Fehlwerten
- **GIVEN** ein aktives Training mit zwei Sätzen ohne Werte
- **WHEN** der Nutzer auf der Uhr „Beenden“ tippt
- **THEN** öffnet das iPhone das Training und zeigt den Dialog „Training beenden?“

#### Scenario: Beenden ohne Fehlwerte
- **GIVEN** ein aktives Training, alle Sätze erfasst, Trainingsscreen geschlossen
- **WHEN** der Nutzer auf der Uhr „Beenden“ tippt
- **THEN** ist das Training beendet und erscheint im Tagebuch

#### Scenario: Beenden mit offenem Trainingsscreen
- **GIVEN** ein aktives Training mit einem Satz ohne Werte, Trainingsscreen offen
- **WHEN** der Nutzer auf der Uhr „Beenden“ tippt
- **THEN** bleibt der Dialog „Training beenden?“ im Screen stehen, und „Ohne Werte beenden“ beendet das Training

#### Scenario: Rückkehr aus dem Hintergrund
- **GIVEN** die App ist im Hintergrund, der Trainingsscreen offen und ein Satz ohne Werte
- **WHEN** der Nutzer auf der Uhr „Beenden“ tippt und die App danach über die Live Activity öffnet
- **THEN** zeigt der Trainingsscreen den Dialog „Training beenden?“
