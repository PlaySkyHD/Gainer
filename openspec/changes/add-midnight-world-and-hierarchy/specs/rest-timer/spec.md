## MODIFIED Requirements

### Requirement: Kompakte und große Timeransicht

Die kompakte Timerleiste SHALL als Anzeigefenster unten schweben: oben die Segmentskala, darunter links der Kicker „Pause · von M:SS“ bzw. „Angehalten“ über dem Countdown und rechts „Als Nächstes“ mit Übung, Satz und „95 kg × 8“, ab Textgröße 1,3 ohne Werte unter dem Countdown; unten Anhalten/Fortsetzen (⏸/▶), „+15 s“ und ✕. Ein Stopp-Symbol MUST entfallen. Im Training trägt die Leiste den Glow. Antippen, Hochziehen oder der Timer-Knopf öffnen die große Ansicht.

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

#### Scenario: Als Nächstes neben der Restzeit
- **GIVEN** eine laufende Pause, der nächste offene Satz ist Kniebeuge Satz 2 mit Vorwert 95 kg × 8, Textgröße unter 1,3
- **WHEN** die Pausenleiste erscheint
- **THEN** steht rechts neben „1:24“ die Kennung „ALS NÄCHSTES“ über „Kniebeuge · Satz 2“ und „95 kg × 8“, und VoiceOver liest „Als Nächstes: Kniebeuge, Satz 2, 95 Kilogramm mal 8“

#### Scenario: Als Nächstes bei großer Schrift
- **GIVEN** dieselbe Pause bei Textgröße 1,3 oder größer
- **WHEN** die Pausenleiste erscheint
- **THEN** steht „Als Nächstes · Kniebeuge · Satz 2“ unter der Restzeit ohne Gewicht und Wiederholungen, und nichts läuft über

#### Scenario: Glow und Verlauf in Mitternacht
- **GIVEN** die Farbwelt Mitternacht im Dunkelmodus ohne „Kontrast erhöhen“ und eine laufende Pause im Training
- **WHEN** die Pausenleiste erscheint
- **THEN** trägt sie den einzigen Glow des Screens, der Pausenbalken zeigt den Verlauf von Türkis zu Mint, und die Übungskarte darüber trägt keinen Glow
