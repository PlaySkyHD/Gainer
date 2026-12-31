## ADDED Requirements

### Requirement: Hinweis bei auffälligem Satz

Weicht ein erfasster Satz des laufenden Trainings nach der Regel „Auffällige Sätze“ (`year-review`) vom Median der Arbeitssätze derselben Übung und Art aus beendeten Trainings ab, SHALL die App auf dem iPhone unter dem Satz den üblichen Wert mit „Korrigieren“ und „Stimmt so“ zeigen. Der Satz bleibt gespeichert; der Hinweis MUST NOT Eingabe, Pause oder Beenden aufhalten und MUST NOT Werte ändern. Eine Übung mit offenem Hinweis klappt nicht zu.

#### Scenario: Wiederholungen vertippt
- **GIVEN** üblich sind 80 kg × 8 aus mindestens 8 Arbeitssätzen beendeter Trainings
- **WHEN** der Nutzer im laufenden Training 80 × 88 erfasst
- **THEN** steht unter dem Satz „Üblich sind hier 8 Wdh.“ mit „Korrigieren“ und „Stimmt so“, und 80 × 88 ist gespeichert

#### Scenario: Gewicht vertippt
- **GIVEN** üblich sind 80 kg × 8
- **WHEN** der Nutzer 800 × 8 erfasst
- **THEN** steht unter dem Satz „Üblich sind hier 80 kg“

#### Scenario: Übliche Schwankung
- **GIVEN** üblich sind 80 kg × 8
- **WHEN** der Nutzer 80 × 12, 90 × 8, einen Aufwärmsatz oder einen leichten Dropsatz erfasst
- **THEN** erscheint kein Hinweis, ebenso wenig bei nur 7 Vergleichswerten

#### Scenario: Derselbe Tippfehler zweimal
- **GIVEN** üblich sind 80 kg × 8
- **WHEN** der Nutzer im selben Training zweimal 80 × 88 erfasst
- **THEN** steht unter beiden Sätzen der Hinweis

#### Scenario: Während der Eingabe
- **GIVEN** ein erfasster Satz mit 80 × 8 ohne Hinweis
- **WHEN** der Nutzer das Gewicht auf 85 ändert und dabei zuerst „8“ im Feld steht
- **THEN** erscheint weder während der Eingabe noch danach ein Hinweis

#### Scenario: Hinweis bleibt offen
- **GIVEN** eine vollständig erfasste Übung mit offenem Hinweis
- **WHEN** der Nutzer in einer anderen Übung weitermacht und das Training beendet, ohne zu antworten
- **THEN** bleibt die Übung bis zum Ende offen, das Training endet ohne Rückfrage zum Hinweis, der Satz zählt, und der Jahresrückblick fragt später nach

#### Scenario: Satz von Uhr oder Sperrbildschirm
- **GIVEN** ein auffälliger Satz, der auf der Uhr oder dem Sperrbildschirm erfasst wurde
- **WHEN** der Nutzer das Training auf dem iPhone öffnet
- **THEN** steht dort der Hinweis; Uhr und Sperrbildschirm zeigen keinen

### Requirement: Antwort auf den Hinweis

„Korrigieren“ SHALL das auffällige Feld fokussieren und seinen Wert markieren, bei zwei auffälligen Feldern das Gewicht. „Stimmt so“ SHALL dieselbe Bestätigung speichern wie der Jahresrückblick; sie gilt nur für genau diese Werte und verlässt das Gerät nicht. Scheitert das Speichern, MUST der Hinweis mit Fehlermeldung stehen bleiben.

#### Scenario: Korrigieren
- **GIVEN** ein Hinweis unter 80 × 88
- **WHEN** der Nutzer „Korrigieren“ tippt, „8“ eingibt und das Feld verlässt
- **THEN** ersetzt die 8 die markierte 88, und der Hinweis verschwindet

#### Scenario: Stimmt so
- **GIVEN** ein Hinweis unter 80 × 88, offline
- **WHEN** der Nutzer „Stimmt so“ tippt und die App neu startet
- **THEN** erscheint der Hinweis nicht wieder, und der Jahresrückblick des Jahres, in dem das Training begann, fragt nicht nach diesem Satz

#### Scenario: Anderer Wert nach der Bestätigung
- **GIVEN** 80 × 88 ist bestätigt
- **WHEN** der Nutzer den Satz auf 80 × 80 ändert
- **THEN** erscheint der Hinweis wieder

#### Scenario: Antwort im Jahresrückblick
- **GIVEN** ein fortgesetztes Training mit offenem Hinweis
- **WHEN** derselbe Satz im Jahresrückblick bestätigt wird
- **THEN** verschwindet der Hinweis im offenen Training

#### Scenario: Speichern scheitert
- **GIVEN** der lokale Speicher lehnt die Bestätigung ab
- **WHEN** der Nutzer „Stimmt so“ tippt
- **THEN** bleibt der Hinweis mit „Das ließ sich nicht speichern. Versuche es noch einmal.“ stehen, und der Satz ist unverändert

### Requirement: Hinweis bei großer Schrift und VoiceOver

Der Hinweis MUST bei großer Schrift umbrechen und seine Tasten stapeln, ohne abzuschneiden. VoiceOver MUST den Text als eigenes Element lesen und den üblichen Wert nach dem Erfassen ansagen.

#### Scenario: Große Schrift
- **GIVEN** ein Hinweis bei Textgröße 2,0 auf 320 pt
- **WHEN** das Training angezeigt wird
- **THEN** stehen „Korrigieren“ und „Stimmt so“ untereinander, und nichts läuft über

#### Scenario: VoiceOver
- **GIVEN** üblich sind 80 kg × 8
- **WHEN** der Nutzer mit VoiceOver Satz 2 von Bankdrücken mit 80 × 88 erfasst
- **THEN** hört er „Bankdrücken: Satz 2 erfasst“ und „Üblich sind hier 8 Wiederholungen“, und die Tasten heißen „Satz 2 korrigieren“ und „Satz 2 stimmt so“
