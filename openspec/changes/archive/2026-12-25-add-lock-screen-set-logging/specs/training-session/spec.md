## ADDED Requirements

### Requirement: Satz auf dem Sperrbildschirm abhaken

„Satz erledigt“ in der Live-Aktivität MUST den gezeigten nächsten offenen Satz mit den gezeigten Werten erfassen wie „Satz von der Uhr abhaken“, ohne die App zu öffnen und ohne Entsperren zu verlangen. „Timer automatisch starten“ gilt auch hier, auch wenn die vorige Pause bei angehaltener App ablief. Ein Befehl für einen erfassten oder anderen Satz, ein anderes Training oder ein weiterer Tipp binnen 1 s nach dem Erfassen MUST nichts ändern.

#### Scenario: Gezeigten Satz abhaken
- **GIVEN** das iPhone ist gesperrt und die Karte zeigt Bankdrücken Satz 2 von 4 mit 80 kg und 8 Wdh.
- **WHEN** der Nutzer den Haken tippt
- **THEN** ist Satz 2 mit 80 kg × 8 und Satzzeit gespeichert, RIR und Notiz sind unverändert, und die Karte zeigt Satz 3

#### Scenario: Doppelter Tipp
- **GIVEN** die Karte zeigt Satz 2
- **WHEN** der Nutzer den Haken zweimal schnell hintereinander tippt
- **THEN** ist nur Satz 2 erfasst

#### Scenario: Veralteter Stand
- **GIVEN** der Nutzer hat Satz 2 an der Uhr erfasst, die Karte zeigt ihn noch ohne Anpassung
- **WHEN** er dort den Haken tippt
- **THEN** ändert sich kein Satz

#### Scenario: Abmelden
- **GIVEN** Konto A hat ein aktives Training mit Live-Aktivität
- **WHEN** Konto A abgemeldet wird und danach ein Befehl der Karte eintrifft
- **THEN** ändert er weder Daten von A noch von einem anderen Konto

#### Scenario: Offline
- **GIVEN** ein gesperrtes iPhone ohne Netz
- **WHEN** der Nutzer den Haken tippt
- **THEN** ist der Satz auf dem Gerät gespeichert und wird nach dem nächsten Öffnen mit Netz genau einmal synchronisiert

#### Scenario: Parallele Cardio-Einheit
- **GIVEN** ein aktives Training und eine laufende Cardio-Einheit mit eigener Live-Aktivität
- **WHEN** der Nutzer den Haken der Trainingskarte tippt
- **THEN** ist der gezeigte Satz erfasst, und die Cardio-Einheit läuft unverändert weiter

### Requirement: Werte auf dem Sperrbildschirm anpassen

„−“ und „+“ der Live-Aktivität MUST das Gewicht um 2,5 kg bzw. 5 lbs, Wiederholungen um 1 und Sekunden oder Meter um 5 ändern, innerhalb der Grenzen des iPhones. Startwerte und Maß folgen der Uhr, nie einem Vorschlag. Angepasste Werte speichert erst „Satz erledigt“; zwischen App, Uhr und Live-Aktivität gilt je Satz die jüngere Änderung.

#### Scenario: Gewicht und Wiederholungen
- **GIVEN** die Karte zeigt 80 kg und 8 Wdh.
- **WHEN** der Nutzer „+“ beim Gewicht, „−“ bei Wdh. und den Haken tippt
- **THEN** ist der Satz mit 82,5 kg × 7 gespeichert

#### Scenario: Anpassen ohne Abhaken
- **GIVEN** die Karte zeigt 80 kg
- **WHEN** der Nutzer „+“ tippt und die App öffnet
- **THEN** ist der Satz in der App unverändert offen

#### Scenario: Spätere Änderung in der App
- **GIVEN** der Nutzer hat auf der Karte „+“ getippt
- **WHEN** er danach in der App für diesen Satz 90 kg einträgt
- **THEN** zeigt die Karte 90 kg

#### Scenario: Vorschlag aktiv
- **GIVEN** „Vorschläge als Vorwerte“ zeigt in der App 82,5 kg, die letzte Einheit war 80 kg
- **WHEN** das iPhone gesperrt wird
- **THEN** zeigt die Karte 80 kg

#### Scenario: Halteübung und Tragen
- **GIVEN** der nächste Satz ist Farmer’s Walk mit 32 kg und 40 m
- **WHEN** der Nutzer bei den Metern „+“ und den Haken tippt
- **THEN** ist der Satz mit 32 kg und 45 m gespeichert; bei einer Halteübung zeigt die Karte Sekunden in Fünferschritten

#### Scenario: Untergrenze
- **GIVEN** die Karte zeigt 1 Wdh.
- **WHEN** der Nutzer „−“ tippt
- **THEN** bleibt der Wert 1

### Requirement: Unbestätigter Satz auf dem Sperrbildschirm

Bestätigt die App das Erfassen nicht binnen 8 s oder scheitert das Speichern, MUST die Live-Aktivität statt der Bedienzeile „Nicht bestätigt. Gainer öffnen“ zeigen und den Satz nicht als erledigt. Ein bis dahin nicht angenommener Befehl MUST verfallen. Beim nächsten Öffnen der App MUST sie den gespeicherten Stand zeigen.

#### Scenario: App vom System beendet
- **GIVEN** iOS hat die App beendet und das iPhone ist gesperrt
- **WHEN** der Nutzer den Haken tippt und iOS die App im Hintergrund startet
- **THEN** steht spätestens nach 8 s „Nicht bestätigt. Gainer öffnen“, und der Satz bleibt auch nach dem Öffnen offen

#### Scenario: Start bei gesperrtem iPhone
- **GIVEN** iOS hat die App bei gesperrtem iPhone für „Satz erledigt“ gestartet
- **WHEN** der Nutzer entsperrt und die App öffnet
- **THEN** ist er weiter angemeldet und sieht sein laufendes Training

#### Scenario: Speichern scheitert
- **GIVEN** der lokale Speicher lehnt die Änderung ab
- **WHEN** der Nutzer den Haken tippt
- **THEN** zeigt die Karte „Nicht bestätigt. Gainer öffnen“

#### Scenario: Rückkehr in die App
- **GIVEN** die Karte zeigt „Nicht bestätigt. Gainer öffnen“
- **WHEN** der Nutzer die App öffnet
- **THEN** zeigt die Karte den nächsten offenen Satz des gespeicherten Trainings mit Bedienzeile
