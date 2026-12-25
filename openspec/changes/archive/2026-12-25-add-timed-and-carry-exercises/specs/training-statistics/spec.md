## ADDED Requirements

### Requirement: Kennzahlen für Zeit und Strecke

Erfasste Sätze auf Zeit oder Strecke SHALL als Sätze zählen, auch je Muskel. Sie MUST NOT in Wiederholungen, Volumen, 1RM, maximales Gewicht und Wiederholungsrekorde eingehen; „Wdh. je Satz“ im Verlauf teilt nur durch Sätze in Wiederholungen. Je Training und Übung kommen längste Zeit, weiteste Strecke und höchstes Gewicht (eingetragenes Gewicht × Gewichtsfaktor, ohne Körpergewicht) dazu. „Auf Zeit“ hat kein Gewicht; ein gespeicherter Wert zählt dort nicht. App und Server MUST gleich rechnen.

#### Scenario: Gemischtes Training
- **GIVEN** ein Training mit zwei Sätzen Bankdrücken 50 kg × 10 und drei Sätzen Unterarmstütz mit 60, 50 und 45 Sekunden
- **WHEN** die Kennzahlen berechnet werden
- **THEN** sind es 5 Sätze, 20 Wiederholungen und 1.000 kg Volumen, und die längste Zeit ist 60 Sekunden

### Requirement: Übungsliste mit Zeit und Strecke

Hat das jüngste Training einer Übung nur Sätze auf Zeit oder Strecke, SHALL ihre Zeile in der Statistik statt des 1RM die weiteste Strecke, ohne Strecke die längste Zeit zeigen, dazu das höchste Gewicht, wenn es eines gibt.

#### Scenario: Unterarmstütz in der Übungsliste
- **GIVEN** Unterarmstütz mit einer längsten Zeit von 90 Sekunden
- **WHEN** der Nutzer die Statistik öffnet
- **THEN** zeigt die Zeile „Max. 1:30 min“ und kein 1RM

### Requirement: Rekorde für Zeit und Strecke

Das System SHALL je Übung Rekordverläufe für längste Zeit, weiteste Strecke und höchstes Gewicht bei Zeit- und Streckensätzen führen; ein Rekord MUST den Bestwert strikt übertreffen. Rekorde in Wiederholungen aus der Zeit vor einem Typwechsel bleiben daneben bestehen und werden nicht umgerechnet. Die Übungsstatistik zeigt jede Messart mit ihrer Einheit.

#### Scenario: Längere Haltezeit
- **GIVEN** Unterarmstütz mit bisher 60 Wiederholungen und danach 45 Sekunden als Bestwerte
- **WHEN** der Nutzer 50 Sekunden hält
- **THEN** ist die längste Zeit mit 50 Sekunden ein neuer Rekord, und „Max. Wdh.“ bleibt 60

### Requirement: Vergleich bei Zeit und Strecke

Der beste Satz auf Zeit oder Strecke SHALL der mit dem höchsten Gewicht sein, dann der weitesten Strecke, dann der längsten Dauer. Verglichen MUST er mit dem letzten Training derselben Messart werden. Hat nur einer der beiden Sätze eine Strecke, fehlen Änderung und Richtung.

#### Scenario: Gleiches Gewicht, mehr Strecke
- **GIVEN** Farmer's Walk zuletzt mit 32 kg über 30 m
- **WHEN** das heutige Training 32 kg über 40 m enthält
- **THEN** ist die Änderung +10 m und die Richtung aufwärts

#### Scenario: Strecke gegen Dauer
- **GIVEN** Farmer's Walk zuletzt mit 32 kg über 30 m
- **WHEN** das heutige Training 32 kg für 45 Sekunden enthält
- **THEN** stehen beide Werte ohne Änderung und Richtung

### Requirement: Trainingsanalyse ohne Zeit und Strecke

Misst der jüngste erfasste Block einer Übung im Zeitraum auf Zeit oder Strecke, SHALL die Trainingsanalyse für sie weder Status noch Ermüdung oder Empfehlung ausgeben. Ihre Arbeitssätze MUST in den Wochensätzen zählen. Der Kontext der Übung sagt, dass es dafür keine Empfehlung gibt.

#### Scenario: Unterarmstütz in der Analyse
- **GIVEN** vier Trainings mit je drei Sätzen Unterarmstütz auf Zeit
- **WHEN** die Analyse rechnet
- **THEN** fehlt der Unterarmstütz in den Übungen, und die Wochensätze enthalten seine Sätze
