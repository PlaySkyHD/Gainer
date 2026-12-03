## MODIFIED Requirements

### Requirement: Kompakte und große Timeransicht

Die kompakte Timerleiste SHALL als Anzeigefenster unten schweben: oben die Segmentskala, darunter der Kicker „Pause · von M:SS“ bzw. „Angehalten“ über dem Countdown und „Als Nächstes“, unten Anhalten/Fortsetzen (⏸/▶), „−15 s“, „+15 s“ und ✕. Ein Stopp-Symbol MUST entfallen. Im Training trägt die Leiste den Glow, in Mitternacht der Pausenbalken den Verlauf. Antippen, Hochziehen oder der Timer-Knopf öffnen die große Ansicht.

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

#### Scenario: Glow und Verlauf in Mitternacht
- **GIVEN** die Farbwelt Mitternacht im Dunkelmodus ohne „Kontrast erhöhen“ und eine laufende Pause im Training
- **WHEN** die Pausenleiste erscheint
- **THEN** trägt sie den einzigen Glow des Screens, der Pausenbalken zeigt den Verlauf von Türkis zu Mint, und die Übungskarte darüber trägt keinen Glow

### Requirement: Anpassen nur, solange es wirkt

In der großen Ansicht MUST „−15 s“ und „+15 s“ nach Ablauf deaktiviert sein und in der Leiste beide fehlen, weil sie dann nichts ändern, und für VoiceOver „15 Sekunden weniger“ bzw. „15 Sekunden mehr“ heißen.

#### Scenario: Abgelaufene Pause verlängern
- **GIVEN** die Pause ist abgelaufen und die große Ansicht offen
- **WHEN** der Nutzer „+15 s“ betrachtet
- **THEN** ist der Button ausgegraut und für VoiceOver deaktiviert

#### Scenario: Leiste nach Ablauf
- **GIVEN** die Pause ist abgelaufen und die große Ansicht geschlossen
- **WHEN** der Nutzer die Pausenleiste betrachtet
- **THEN** fehlen „−15 s“ und „+15 s“, ✕ „Pause beenden“ bleibt

## ADDED Requirements

### Requirement: Pause in der Leiste anpassen

„−15 s“ links von „+15 s“ in gleicher Tastenform SHALL die Restzeit direkt in der Leiste ändern, ohne die große Ansicht zu öffnen; VoiceOver nennt sie „15 Sekunden weniger“ bzw. „15 Sekunden mehr“. „−15 s“ MUST die Restzeit nie unter 0 setzen: Bei weniger als 15 s läuft die Pause ab.

#### Scenario: Pause in der Leiste kürzen
- **GIVEN** eine laufende Pause mit 2:15 Restzeit im Training
- **WHEN** der Nutzer in der Pausenleiste „−15 s“ tippt
- **THEN** zeigt die Leiste 2:00, ohne die große Ansicht zu öffnen

#### Scenario: Kürzen geht nie unter 0
- **GIVEN** eine laufende oder angehaltene Pause mit 0:10 Restzeit
- **WHEN** der Nutzer in der Pausenleiste „−15 s“ tippt
- **THEN** ist die Pause mit 0:00 abgelaufen, und „−15 s“ und „+15 s“ fehlen

### Requirement: Als Nächstes in der Pausenleiste

Rechts neben dem Countdown SHALL die Kennung „Als Nächstes“ über Übung und Satz und den Werten („95 kg × 8“) stehen. Ab Textgröße 1,3 steht „Als Nächstes · Übung · Satz“ ohne Werte als Zeile unter dem Countdown. VoiceOver liest es als ein Element.

#### Scenario: Als Nächstes neben der Restzeit
- **GIVEN** eine laufende Pause, der nächste offene Satz ist Kniebeuge Satz 2 mit Vorwert 95 kg × 8, Textgröße unter 1,3
- **WHEN** die Pausenleiste erscheint
- **THEN** steht rechts neben „1:24“ die Kennung „ALS NÄCHSTES“ über „Kniebeuge · Satz 2“ und „95 kg × 8“, und VoiceOver liest „Als Nächstes: Kniebeuge, Satz 2, 95 Kilogramm mal 8“

#### Scenario: Als Nächstes bei großer Schrift
- **GIVEN** dieselbe Pause bei Textgröße 1,3 oder größer
- **WHEN** die Pausenleiste erscheint
- **THEN** steht „Als Nächstes · Kniebeuge · Satz 2“ unter der Restzeit ohne Gewicht und Wiederholungen, und nichts läuft über

### Requirement: Pausenleiste bei großer Schrift

Kennungen, „Als Nächstes“ und die Beschriftungen „−15 s“ und „+15 s“ SHALL mit der Textgröße bis zum 1,5-fachen wachsen; die Beschriftungen MUST NOT in ihre Taste schrumpfen. Der Countdown ist eine Anzeige, bis 1,3 gekappt und nie kleiner als bei Textgröße 1. Passen die Tasten nicht in eine Reihe, stehen „−15 s“ und „+15 s“ gleich breit in einer eigenen Reihe darunter. Auf 320 pt läuft bei 1,3 und 2,0 nichts über.

#### Scenario: Beschriftungen wachsen mit
- **GIVEN** eine laufende Pause bei Textgröße 2,0
- **WHEN** die Pausenleiste erscheint
- **THEN** sind „−15 s“, „+15 s“ und „Kniebeuge · Satz 2“ 1,5-mal so groß wie bei Textgröße 1, und „−15 s“ und „+15 s“ sind gleich groß

#### Scenario: Bedienzeile teilt sich auf
- **GIVEN** eine laufende Pause auf 320 pt bei Textgröße 2,0
- **WHEN** die Pausenleiste erscheint
- **THEN** stehen Anhalten und ✕ in der ersten Reihe, „−15 s“ und „+15 s“ halbe-halbe darunter, alle Tasten vollständig im Bild und tippbar

#### Scenario: Eine Reihe bei normaler Schrift
- **GIVEN** eine laufende Pause auf 393 pt bei Textgröße 1
- **WHEN** die Pausenleiste erscheint
- **THEN** stehen Anhalten, „−15 s“, „+15 s“ und ✕ in einer Reihe
